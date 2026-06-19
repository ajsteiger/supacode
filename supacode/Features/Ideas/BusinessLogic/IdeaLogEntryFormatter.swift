import Foundation

nonisolated enum IdeaLogEntryFormatter {
  static func header(title: String) -> String {
    "# \(title)\n\n"
  }

  static func entry(note: String, date: Date) -> String {
    let timestamp = ISO8601DateFormatter().string(from: date)
    let lines = normalizedLines(from: note)
    guard let first = lines.first else { return "" }
    let continuation = lines.dropFirst()
      .map { "  \($0)" }
      .joined(separator: "\n")
    if continuation.isEmpty {
      return "- \(timestamp) \(first)\n"
    }
    return "- \(timestamp) \(first)\n\(continuation)\n"
  }

  private static func normalizedLines(from note: String) -> [String] {
    note
      .replacing("\r\n", with: "\n")
      .replacing("\r", with: "\n")
      .split(separator: "\n", omittingEmptySubsequences: false)
      .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
      .filter { !$0.isEmpty }
  }
}
