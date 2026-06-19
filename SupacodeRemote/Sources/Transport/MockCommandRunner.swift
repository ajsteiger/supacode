import Foundation

/// In-memory ``RemoteCommandRunner`` for tests and SwiftUI previews.
///
/// Looks up canned output by exact command string, then by substring, so tests
/// can register responses for command fragments (e.g. `"worktree list"`).
actor MockCommandRunner: RemoteCommandRunner {
  /// Recorded commands, in invocation order — useful for assertions.
  private(set) var commands: [String] = []
  private var responses: [String: String]
  private var failingSubstrings: Set<String>

  init(responses: [String: String] = [:], failingSubstrings: Set<String> = []) {
    self.responses = responses
    self.failingSubstrings = failingSubstrings
  }

  func setResponse(_ output: String, for substring: String) {
    responses[substring] = output
  }

  func connect() async throws {}

  func run(_ command: String) async throws -> CommandResult {
    commands.append(command)

    for fragment in failingSubstrings where command.contains(fragment) {
      throw RemoteError.commandFailed(command: command, message: "mock failure for \(fragment)")
    }

    if let exact = responses[command] {
      return CommandResult(output: exact)
    }
    for (key, value) in responses where command.contains(key) {
      return CommandResult(output: value)
    }
    return CommandResult(output: "")
  }

  func stream(_ command: String) async throws -> AsyncThrowingStream<String, Error> {
    commands.append(command)
    let output = responses.first { command.contains($0.key) }?.value ?? ""
    return AsyncThrowingStream { continuation in
      if !output.isEmpty { continuation.yield(output) }
      continuation.finish()
    }
  }

  func close() async {}
}
