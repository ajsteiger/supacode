import Foundation

/// Parses the textual output of the `supacode` CLI.
///
/// The CLI underlines the focused/running row with the ANSI sequence
/// `ESC[4m … ESC[0m` (see `ListFormatting.swift` in the macOS app). List rows are
/// otherwise a bare ID per line; script rows are tab-separated
/// `<uuid>\t<kind>\t<displayName>`.
enum CLIOutputParser {
  private static let ansiRegex = try! NSRegularExpression(pattern: "\u{001B}\\[[0-9;]*m")

  /// Strips all ANSI SGR escape sequences from a string.
  static func stripANSI(_ text: String) -> String {
    let range = NSRange(text.startIndex..<text.endIndex, in: text)
    return ansiRegex.stringByReplacingMatches(in: text, range: range, withTemplate: "")
  }

  /// Non-empty, ANSI-stripped lines paired with whether the raw line was
  /// underlined (focused/running).
  static func rows(_ output: String) -> [(value: String, marked: Bool)] {
    output
      .split(separator: "\n", omittingEmptySubsequences: false)
      .map(String.init)
      .compactMap { rawLine in
        let marked = rawLine.contains("\u{001B}[4m")
        let value = stripANSI(rawLine).trimmingCharacters(in: .whitespaces)
        guard !value.isEmpty else { return nil }
        return (value, marked)
      }
  }

  static func repos(_ output: String) -> [Repo] {
    rows(output).map { Repo(id: $0.value) }
  }

  /// Worktree rows are tab-separated `<id>\t<repo>\t<branch>`. Older Mac apps
  /// emit a bare `<id>`, so the repo/branch columns are optional.
  static func worktrees(_ output: String) -> [Worktree] {
    rows(output).compactMap { row in
      let columns = row.value.split(separator: "\t", omittingEmptySubsequences: false).map(String.init)
      guard let id = columns.first, !id.isEmpty else { return nil }
      let repo = columns.count > 1 ? columns[1] : ""
      let branch = columns.count > 2 ? columns[2] : ""
      return Worktree(id: id, focused: row.marked, repo: repo, branch: branch)
    }
  }

  static func tabs(_ output: String) -> [Tab] {
    rows(output).map { Tab(id: $0.value, focused: $0.marked) }
  }

  static func surfaces(_ output: String) -> [Surface] {
    rows(output).map { Surface(id: $0.value, focused: $0.marked) }
  }

  static func scripts(_ output: String) -> [Script] {
    rows(output).compactMap { row in
      let columns = row.value.split(separator: "\t", omittingEmptySubsequences: false).map(String.init)
      guard let id = columns.first, !id.isEmpty else { return nil }
      let kind = columns.count > 1 ? columns[1] : ""
      let name = columns.count > 2 ? columns[2] : ""
      return Script(id: id, kind: kind, name: name, running: row.marked)
    }
  }
}
