import Foundation

/// POSIX shell single-quote escaping.
///
/// Wrapping an argument in single quotes makes the shell treat every character
/// literally; the only character that needs care is the single quote itself,
/// which is emitted as the classic `'\''` sequence (close-quote, escaped quote,
/// reopen-quote). This is the safe way to interpolate arbitrary worktree IDs and
/// user-typed terminal input into a remote command line.
enum ShellQuote {
  static func quote(_ value: String) -> String {
    if value.isEmpty { return "''" }
    // Fast path: only quote when something could be interpreted by the shell.
    let safe = CharacterSet(charactersIn:
      "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789-_./=:@,")
    if value.unicodeScalars.allSatisfy({ safe.contains($0) }) {
      return value
    }
    let escaped = value.replacingOccurrences(of: "'", with: "'\\''")
    return "'\(escaped)'"
  }

  /// Join an argv into a single safely-quoted command line.
  static func line(_ argv: [String]) -> String {
    argv.map(quote).joined(separator: " ")
  }
}
