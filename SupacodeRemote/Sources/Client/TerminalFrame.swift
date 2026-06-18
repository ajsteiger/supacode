import Foundation

/// A single frame from `supacode surface watch`. The Mac sends newline-
/// delimited JSON: one full snapshot, then line-level patches (so an idle
/// terminal costs almost nothing on the wire), plus periodic heartbeats.
enum TerminalFrame {
  /// Full screen snapshot — replace the whole grid.
  case full(lines: [String])
  /// Line patch. `total` is the new line count (truncate beyond it); `changes`
  /// are `(index, text)` pairs for the lines that changed since the last frame.
  case patch(total: Int, changes: [(index: Int, text: String)])
  /// No change since the last frame — keepalive only.
  case heartbeat
  /// The surface no longer exists.
  case gone

  /// Parses one newline-delimited JSON frame. Nil if empty/malformed/unknown,
  /// so a stray partial line is simply skipped.
  init?(jsonLine: String) {
    let trimmed = jsonLine.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !trimmed.isEmpty,
      let data = trimmed.data(using: .utf8),
      let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
      let type = object["t"] as? String
    else { return nil }

    switch type {
    case "f":
      self = .full(lines: (object["lines"] as? [String]) ?? [])
    case "p":
      let total = object["n"] as? Int ?? 0
      let raw = object["c"] as? [[Any]] ?? []
      let changes: [(index: Int, text: String)] = raw.compactMap { pair in
        guard pair.count == 2, let index = pair[0] as? Int, let text = pair[1] as? String
        else { return nil }
        return (index, text)
      }
      self = .patch(total: total, changes: changes)
    case "h":
      self = .heartbeat
    case "g":
      self = .gone
    default:
      return nil
    }
  }
}
