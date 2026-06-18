import XCTest

@testable import SupacodeRemote

@MainActor
final class SurfaceMirrorTests: XCTestCase {
  private func mirror(streaming response: String) -> SurfaceMirror {
    let runner = MockCommandRunner(responses: ["surface watch": response])
    let client = SupacodeClient(runner: runner, config: ConnectionConfig(host: "mac", username: "me"))
    let mirror = SurfaceMirror()
    mirror.start(client: client, worktree: "wt1", surface: "s1")
    return mirror
  }

  /// Drives the mirror's background task to completion deterministically.
  private func drainUntilEnded(_ mirror: SurfaceMirror) async {
    for _ in 0..<10_000 where mirror.status != .ended { await Task.yield() }
  }

  func testFullThenPatchAppliesChangedLine() async {
    let mirror = mirror(
      streaming: #"{"t":"f","lines":["a","b"]}"# + "\n" + #"{"t":"p","n":2,"c":[[1,"B"]]}"# + "\n")
    await drainUntilEnded(mirror)
    XCTAssertEqual(mirror.status, .ended)
    XCTAssertEqual(mirror.lines, ["a", "B"])
  }

  func testPatchGrowsGrid() async {
    let mirror = mirror(
      streaming: #"{"t":"f","lines":["a"]}"# + "\n" + #"{"t":"p","n":3,"c":[[2,"z"]]}"# + "\n")
    await drainUntilEnded(mirror)
    XCTAssertEqual(mirror.lines, ["a", "", "z"])
  }

  func testPatchShrinksGrid() async {
    let mirror = mirror(
      streaming: #"{"t":"f","lines":["a","b","c"]}"# + "\n" + #"{"t":"p","n":1,"c":[]}"# + "\n")
    await drainUntilEnded(mirror)
    XCTAssertEqual(mirror.lines, ["a"])
  }

  func testGoneFrameEndsMirror() async {
    let mirror = mirror(streaming: #"{"t":"f","lines":["x"]}"# + "\n" + #"{"t":"g"}"# + "\n")
    await drainUntilEnded(mirror)
    XCTAssertEqual(mirror.status, .ended)
    XCTAssertEqual(mirror.lines, ["x"])
  }
}
