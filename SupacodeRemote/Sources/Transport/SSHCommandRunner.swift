import Citadel
import Crypto
import Foundation
import NIOCore

/// SSH-backed command runner using Citadel (SwiftNIO SSH under the hood).
///
/// One long-lived `SSHClient` is held and reused across commands. The runner is
/// an `actor` so concurrent UI calls serialize safely around the shared client.
///
/// Security note: host-key validation is intentionally permissive
/// (`.acceptAnything()`) for the first iteration — the threat model assumes the
/// transport already runs inside a private Tailscale tailnet. Pinning the host
/// key is a planned follow-up (see README).
actor SSHCommandRunner: RemoteCommandRunner {
  private let config: ConnectionConfig
  private let secret: ConnectionSecret
  private var client: SSHClient?

  init(config: ConnectionConfig, secret: ConnectionSecret) {
    self.config = config
    self.secret = secret
  }

  func connect() async throws {
    if client != nil { return }
    let auth = try Self.authenticationMethod(config: config, secret: secret)
    RemoteLog.ssh.notice(
      "connect → \(self.config.username, privacy: .public)@\(self.config.host, privacy: .public):\(self.config.port, privacy: .public) auth=\(self.config.authKind.rawValue, privacy: .public)"
    )
    do {
      client = try await SSHClient.connect(
        host: config.host,
        port: config.port,
        authenticationMethod: auth,
        hostKeyValidator: .acceptAnything(),
        reconnect: .never
      )
      RemoteLog.ssh.notice("connect → SSH session established")
    } catch {
      let detail = Self.describe(error)
      RemoteLog.ssh.error("connect → failed: \(detail, privacy: .public)")
      throw RemoteError.connectionFailed(detail)
    }
  }

  func run(_ command: String) async throws -> CommandResult {
    try await connect()
    guard let client else { throw RemoteError.notConnected }
    RemoteLog.ssh.debug("run → \(command, privacy: .public)")

    // Stream stdout+stderr so we keep the remote's own text even when the
    // command exits non-zero (Citadel throws `CommandFailed` *after* yielding
    // all output). This is what surfaces e.g. "zsh: command not found: supacode".
    var collected = ""
    do {
      let stream = try await client.executeCommandStream(command, inShell: false)
      for try await chunk in stream {
        switch chunk {
        case .stdout(let buffer), .stderr(let buffer):
          collected += String(buffer: buffer)
        }
      }
      let text = collected.trimmingCharacters(in: .newlines)
      RemoteLog.ssh.debug("run → ok (\(text.count, privacy: .public) bytes)")
      return CommandResult(output: text)
    } catch let failure as SSHClient.CommandFailed {
      let text = collected.trimmingCharacters(in: .whitespacesAndNewlines)
      RemoteLog.ssh.error(
        "run → exit \(failure.exitCode, privacy: .public): \(command, privacy: .public) :: \(text, privacy: .public)"
      )
      let message =
        text.isEmpty
        ? "Command exited \(failure.exitCode) (no output): \(command)"
        : "Command exited \(failure.exitCode): \(text)"
      throw RemoteError.commandFailed(command: command, message: message)
    } catch {
      let detail = Self.describe(error)
      RemoteLog.ssh.error("run → error: \(command, privacy: .public) :: \(detail, privacy: .public)")
      throw RemoteError.commandFailed(command: command, message: detail)
    }
  }

  func stream(_ command: String) async throws -> AsyncThrowingStream<String, Error> {
    try await connect()
    guard let client else { throw RemoteError.notConnected }
    RemoteLog.ssh.debug("stream → \(command, privacy: .public)")

    // Open the channel and hand back the stream immediately; pump it on a
    // detached task so the actor isn't held for the (unbounded) lifetime of the
    // command. Closing this runner tears down the client, which ends the
    // Citadel stream and finishes the pump.
    let citadel = try await client.executeCommandStream(command, inShell: false)
    let (stream, continuation) = AsyncThrowingStream<String, Error>.makeStream()
    // Detached so pumping the (unbounded) stream never occupies this actor —
    // `run()` must stay free to send input while a watch is live.
    let pump = Task.detached {
      do {
        for try await chunk in citadel {
          switch chunk {
          case .stdout(let buffer), .stderr(let buffer):
            continuation.yield(String(buffer: buffer))
          }
        }
        continuation.finish()
      } catch {
        continuation.finish(throwing: error)
      }
    }
    continuation.onTermination = { _ in pump.cancel() }
    return stream
  }

  func close() async {
    try? await client?.close()
    client = nil
  }

  // MARK: - Helpers.

  /// Rich, debuggable description. NIO/Citadel errors have unhelpful
  /// `localizedDescription`s ("The operation couldn't be completed…"), so
  /// include the concrete error type alongside its full value.
  static func describe(_ error: Error) -> String {
    "\(type(of: error)): \(error)"
  }

  private static func authenticationMethod(
    config: ConnectionConfig,
    secret: ConnectionSecret
  ) throws -> SSHAuthenticationMethod {
    switch (config.authKind, secret) {
    case (.password, .password(let password)):
      return .passwordBased(username: config.username, password: password)
    case (.privateKeyRSA, .privateKeyRSA(let pem)):
      do {
        let key = try Insecure.RSA.PrivateKey(sshRsa: pem)
        return .rsa(username: config.username, privateKey: key)
      } catch {
        throw RemoteError.invalidKey(
          "Could not parse an OpenSSH RSA private key. Ensure it is unencrypted and RSA-format."
        )
      }
    default:
      throw RemoteError.unsupportedAuth("Auth kind does not match the supplied secret.")
    }
  }
}
