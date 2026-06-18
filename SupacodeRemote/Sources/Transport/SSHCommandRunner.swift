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
    do {
      client = try await SSHClient.connect(
        host: config.host,
        port: config.port,
        authenticationMethod: auth,
        hostKeyValidator: .acceptAnything(),
        reconnect: .never
      )
    } catch {
      throw RemoteError.connectionFailed(error.localizedDescription)
    }
  }

  func run(_ command: String) async throws -> CommandResult {
    try await connect()
    guard let client else { throw RemoteError.notConnected }
    do {
      let buffer = try await client.executeCommand(command, mergeStreams: true)
      let text = String(buffer: buffer).trimmingCharacters(in: .newlines)
      return CommandResult(output: text)
    } catch {
      // Non-zero exit or transport error. `mergeStreams: true` means any text the
      // remote printed is consumed by Citadel before the throw, so we surface the
      // error's own description.
      throw RemoteError.commandFailed(command: command, message: "\(error)")
    }
  }

  func close() async {
    try? await client?.close()
    client = nil
  }

  // MARK: - Helpers.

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
