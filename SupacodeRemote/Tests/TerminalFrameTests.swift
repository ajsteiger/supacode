import XCTest

@testable import SupacodeRemote

final class TerminalFrameTests: XCTestCase {
  func testParsesFullFrame() throws {
    let frame = try XCTUnwrap(TerminalFrame(jsonLine: #"{"t":"f","lines":["one","two"]}"#))
    guard case .full(let lines) = frame else { return XCTFail("expected full") }
    XCTAssertEqual(lines, ["one", "two"])
  }

  func testParsesPatchFrame() throws {
    let frame = try XCTUnwrap(TerminalFrame(jsonLine: #"{"t":"p","n":3,"c":[[1,"B"],[2,"C"]]}"#))
    guard case .patch(let total, let changes) = frame else { return XCTFail("expected patch") }
    XCTAssertEqual(total, 3)
    XCTAssertEqual(changes.map(\.index), [1, 2])
    XCTAssertEqual(changes.map(\.text), ["B", "C"])
  }

  func testParsesHeartbeatAndGone() throws {
    guard case .heartbeat = try XCTUnwrap(TerminalFrame(jsonLine: #"{"t":"h"}"#)) else {
      return XCTFail("expected heartbeat")
    }
    guard case .gone = try XCTUnwrap(TerminalFrame(jsonLine: #"{"t":"g"}"#)) else {
      return XCTFail("expected gone")
    }
  }

  func testRejectsMalformedAndUnknown() {
    XCTAssertNil(TerminalFrame(jsonLine: ""))
    XCTAssertNil(TerminalFrame(jsonLine: "   "))
    XCTAssertNil(TerminalFrame(jsonLine: "not json"))
    XCTAssertNil(TerminalFrame(jsonLine: #"{"t":"zzz"}"#))
    XCTAssertNil(TerminalFrame(jsonLine: #"{"no":"type"}"#))
  }

  func testPatchSkipsMalformedPairs() throws {
    // A malformed pair (wrong arity / wrong types) is dropped, not fatal.
    let frame = try XCTUnwrap(TerminalFrame(jsonLine: #"{"t":"p","n":2,"c":[[0,"ok"],[1],["x","y"]]}"#))
    guard case .patch(_, let changes) = frame else { return XCTFail("expected patch") }
    XCTAssertEqual(changes.map(\.index), [0])
    XCTAssertEqual(changes.map(\.text), ["ok"])
  }
}
