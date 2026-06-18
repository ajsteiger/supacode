import Foundation

/// Result of running a single remote command.
struct CommandResult: Sendable {
  /// Combined stdout (+ stderr when merged) text, trimmed of a trailing newline.
  let output: String
}

/// Errors surfaced by the transport / client layers.
enum RemoteError: LocalizedError {
  case notConnected
  case connectionFailed(String)
  case commandFailed(command: String, message: String)
  case unsupportedAuth(String)
  case invalidKey(String)

  var errorDescription: String? {
    switch self {
    case .notConnected:
      return "Not connected to a Supacode host."
    case .connectionFailed(let detail):
      return "Connection failed: \(detail)"
    case .commandFailed(let command, let message):
      return message.isEmpty ? "Command failed: \(command)" : message
    case .unsupportedAuth(let detail):
      return "Unsupported authentication: \(detail)"
    case .invalidKey(let detail):
      return "Invalid private key: \(detail)"
    }
  }
}

/// Abstraction over "run a shell command on the remote machine and give me its
/// output". The real implementation is SSH (``SSHCommandRunner``); tests and
/// previews use ``MockCommandRunner``.
protocol RemoteCommandRunner: Sendable {
  /// Establish (or reuse) the underlying connection.
  func connect() async throws

  /// Run a full shell command line and return its combined output.
  /// Throws ``RemoteError/commandFailed(command:message:)`` on a non-zero exit.
  func run(_ command: String) async throws -> CommandResult

  /// Run a long-lived command and stream its combined stdout/stderr as decoded
  /// text chunks. Returns as soon as the channel is open (it does NOT wait for
  /// the command to finish), so the connection stays free for other commands.
  /// The stream finishes when the command exits or the connection drops.
  /// Used by `surface watch`.
  func stream(_ command: String) async throws -> AsyncThrowingStream<String, Error>

  /// Tear down the connection.
  func close() async
}
