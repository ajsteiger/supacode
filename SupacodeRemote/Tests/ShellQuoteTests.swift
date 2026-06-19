import XCTest

@testable import SupacodeRemote

final class ShellQuoteTests: XCTestCase {
  func testSafeValuePassesThrough() {
    XCTAssertEqual(ShellQuote.quote("worktree-id_123"), "worktree-id_123")
    XCTAssertEqual(ShellQuote.quote("/abs/path/supacode"), "/abs/path/supacode")
  }

  func testEmptyBecomesEmptyQuotes() {
    XCTAssertEqual(ShellQuote.quote(""), "''")
  }

  func testSpacesAreQuoted() {
    XCTAssertEqual(ShellQuote.quote("hello world"), "'hello world'")
  }

  func testSingleQuoteIsEscaped() {
    // git commit -m "it's done"  ->  'it'\''s done'
    XCTAssertEqual(ShellQuote.quote("it's done"), "'it'\\''s done'")
  }

  func testShellMetacharactersAreNeutralized() {
    XCTAssertEqual(ShellQuote.quote("$(rm -rf /)"), "'$(rm -rf /)'")
    XCTAssertEqual(ShellQuote.quote("a; b && c"), "'a; b && c'")
    XCTAssertEqual(ShellQuote.quote("`whoami`"), "'`whoami`'")
  }

  func testLineJoinsArguments() {
    XCTAssertEqual(ShellQuote.line(["supacode", "worktree", "list"]), "supacode worktree list")
    XCTAssertEqual(
      ShellQuote.line(["supacode", "surface", "focus", "--input", "echo hi"]),
      "supacode surface focus --input 'echo hi'"
    )
  }
}
