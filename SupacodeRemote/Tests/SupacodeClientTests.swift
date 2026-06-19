import XCTest

@testable import SupacodeRemote

final class SupacodeClientTests: XCTestCase {
  private func makeClient(
    config: ConnectionConfig = ConnectionConfig(host: "mac", username: "me"),
    responses: [String: String] = [:],
    failing: Set<String> = []
  ) -> (SupacodeClient, MockCommandRunner) {
    let runner = MockCommandRunner(responses: responses, failingSubstrings: failing)
    return (SupacodeClient(runner: runner, config: config), runner)
  }

  func testCommandWrapsInLoginShellByDefault() {
    let (client, _) = makeClient()
    let line = client.command(for: ["worktree", "list"])
    XCTAssertEqual(line, "zsh -lc 'supacode worktree list'")
  }

  func testCommandWithoutLoginShellRunsDirectly() {
    var config = ConnectionConfig(host: "mac", username: "me")
    config.useLoginShell = false
    config.cliPath = "/opt/bin/supacode"
    let (client, _) = makeClient(config: config)
    XCTAssertEqual(client.command(for: ["repo", "list"]), "/opt/bin/supacode repo list")
  }

  func testSendInputQuotesUserInput() async throws {
    // Use direct (non-login-shell) mode so we assert on the inner quoting without
    // the outer `zsh -lc '…'` re-escaping every nested quote.
    var config = ConnectionConfig(host: "mac", username: "me")
    config.useLoginShell = false
    let (client, runner) = makeClient(config: config)
    try await client.sendInput(worktree: "wt 1", tab: "t1", surface: "s1", input: "echo 'hi there'")
    let commands = await runner.commands
    XCTAssertEqual(commands.count, 1)
    let line = commands[0]
    // Worktree id with a space and the single-quote-bearing input must both be
    // neutralized so the remote shell can't reinterpret them.
    XCTAssertTrue(line.contains("--worktree 'wt 1'"), line)
    XCTAssertTrue(line.contains("--input 'echo '\\''hi there'\\'''"), line)
  }

  func testLoginShellDoubleQuotesNestedArguments() {
    let (client, _) = makeClient()
    // Outer `zsh -lc '…'` wraps the already-quoted inner command line.
    let line = client.command(for: ["surface", "focus", "--worktree", "wt 1"])
    XCTAssertTrue(line.hasPrefix("zsh -lc '"), line)
    XCTAssertTrue(line.hasSuffix("'"), line)
  }

  func testListWorktreesParsesResponse() async throws {
    let underline = "\u{001B}[4m"
    let reset = "\u{001B}[0m"
    let (client, _) = makeClient(responses: ["worktree list": "a\n\(underline)b\(reset)"])
    let worktrees = try await client.listWorktrees()
    XCTAssertEqual(worktrees, [Worktree(id: "a", focused: false), Worktree(id: "b", focused: true)])
  }

  func testFocusedOnlyAddsFlag() async throws {
    let (client, runner) = makeClient()
    _ = try await client.listWorktrees(focusedOnly: true)
    let commands = await runner.commands
    XCTAssertTrue(commands[0].contains("worktree list --focused"), commands[0])
  }

  func testActionFailurePropagates() async {
    let (client, _) = makeClient(failing: ["worktree delete"])
    do {
      try await client.deleteWorktree("wt1")
      XCTFail("Expected failure")
    } catch {
      XCTAssertTrue(error is RemoteError)
    }
  }

  func testNewTabReturnsPrintedID() async throws {
    let (client, _) = makeClient(responses: ["tab new": "NEW-TAB-UUID\n"])
    let id = try await client.newTab(worktree: "wt1")
    XCTAssertEqual(id, "NEW-TAB-UUID")
  }
}
