import XCTest

@testable import SupacodeRemote

final class CLIOutputParserTests: XCTestCase {
  private let underline = "\u{001B}[4m"
  private let reset = "\u{001B}[0m"

  func testStripANSIRemovesSGRSequences() {
    let input = "\(underline)focused-id\(reset)"
    XCTAssertEqual(CLIOutputParser.stripANSI(input), "focused-id")
  }

  func testRowsSkipBlankLinesAndDetectMarking() {
    let output = "alpha\n\(underline)beta\(reset)\n\n  gamma  \n"
    let rows = CLIOutputParser.rows(output)
    XCTAssertEqual(rows.map(\.value), ["alpha", "beta", "gamma"])
    XCTAssertEqual(rows.map(\.marked), [false, true, false])
  }

  func testWorktreesParsesFocusFromUnderline() {
    let output = "wt-one\n\(underline)wt-two\(reset)"
    let worktrees = CLIOutputParser.worktrees(output)
    XCTAssertEqual(worktrees, [
      Worktree(id: "wt-one", focused: false),
      Worktree(id: "wt-two", focused: true),
    ])
  }

  func testReposParsesPlainLines() {
    XCTAssertEqual(
      CLIOutputParser.repos("/Users/me/a/\n/Users/me/b/"),
      [Repo(id: "/Users/me/a/"), Repo(id: "/Users/me/b/")]
    )
  }

  func testScriptsParsesTabColumnsAndRunningMark() {
    let running = "\(underline)11111111-1111-1111-1111-111111111111\trun\tDev Server\(reset)"
    let idle = "22222222-2222-2222-2222-222222222222\tcustom\tLint"
    let scripts = CLIOutputParser.scripts("\(running)\n\(idle)")
    XCTAssertEqual(scripts.count, 2)
    XCTAssertEqual(scripts[0].id, "11111111-1111-1111-1111-111111111111")
    XCTAssertEqual(scripts[0].kind, "run")
    XCTAssertEqual(scripts[0].name, "Dev Server")
    XCTAssertTrue(scripts[0].running)
    XCTAssertEqual(scripts[1].name, "Lint")
    XCTAssertFalse(scripts[1].running)
  }

  func testEmptyOutputYieldsNoRows() {
    XCTAssertTrue(CLIOutputParser.worktrees("").isEmpty)
    XCTAssertTrue(CLIOutputParser.worktrees("\n  \n").isEmpty)
  }
}
