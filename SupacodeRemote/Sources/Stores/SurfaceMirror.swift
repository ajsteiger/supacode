import Foundation
import Observation

/// Drives a live, read-only mirror of one remote terminal surface.
///
/// Consumes the `supacode surface watch` stream over a dedicated SSH
/// connection, applies the line-diff frames to a local grid, and exposes it as
/// `lines` for a view to render. The dedicated connection (separate from the
/// command client) means a stalled stream never blocks input sends, and `stop()`
/// can fully tear it down — which ends the remote `watch` process.
@MainActor
@Observable
final class SurfaceMirror {
  enum Status: Equatable {
    case idle
    case connecting
    case live
    /// The surface closed, or the stream finished normally.
    case ended
    case failed(String)
  }

  private(set) var lines: [String] = []
  private(set) var status: Status = .idle

  private var task: Task<Void, Never>?
  private var client: SupacodeClient?

  /// Begins mirroring `surface` in `worktree` using `client` — which must be a
  /// dedicated streaming client (see ``AppModel/makeStreamingClient()``), since
  /// it is disconnected on ``stop()``.
  func start(client: SupacodeClient, worktree: String, surface: String) {
    stop()
    self.client = client
    status = .connecting
    lines = []
    task = Task { [weak self] in
      await self?.run(client: client, worktree: worktree, surface: surface)
    }
  }

  func stop() {
    task?.cancel()
    task = nil
    let client = self.client
    self.client = nil
    if client != nil {
      Task { await client?.disconnect() }
    }
    if status != .idle { status = .ended }
  }

  private func run(client: SupacodeClient, worktree: String, surface: String) async {
    do {
      let stream = try await client.watchSurface(worktree: worktree, surface: surface)
      status = .live
      var buffer = ""
      for try await chunk in stream {
        buffer += chunk
        while let newline = buffer.firstIndex(of: "\n") {
          let line = String(buffer[..<newline])
          buffer.removeSubrange(buffer.startIndex...newline)
          if let frame = TerminalFrame(jsonLine: line) {
            apply(frame)
            if case .gone = frame {
              status = .ended
              return
            }
          } else if let message = Self.errorMessage(jsonLine: line) {
            // The Mac sent a `{"ok":false,"error":…}` envelope rather than
            // frames — e.g. an older app without `surface watch`, or a surface
            // that no longer exists. Surface it instead of silently "ending".
            status = .failed(message)
            return
          }
          // Otherwise a stray/partial line — skip it.
        }
      }
      if status == .live { status = .ended }
    } catch is CancellationError {
      // Stopped intentionally — leave status as set by stop().
    } catch {
      status = .failed((error as? RemoteError)?.errorDescription ?? error.localizedDescription)
    }
  }

  /// Decodes the Mac's command/query error envelope (`{"ok":false,"error":…}`).
  /// Nil for anything that isn't a recognizable error line, so genuine frames
  /// and stray output aren't misread as failures.
  private static func errorMessage(jsonLine: String) -> String? {
    let trimmed = jsonLine.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !trimmed.isEmpty,
      let data = trimmed.data(using: .utf8),
      let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
      object["ok"] as? Bool == false,
      let message = object["error"] as? String
    else { return nil }
    return message
  }

  private func apply(_ frame: TerminalFrame) {
    switch frame {
    case .full(let newLines):
      lines = newLines
    case .patch(let total, let changes):
      if total > lines.count {
        lines.append(contentsOf: Array(repeating: "", count: total - lines.count))
      } else if total < lines.count {
        lines.removeLast(lines.count - total)
      }
      for change in changes where change.index < lines.count {
        lines[change.index] = change.text
      }
    case .heartbeat, .gone:
      break
    }
  }
}
