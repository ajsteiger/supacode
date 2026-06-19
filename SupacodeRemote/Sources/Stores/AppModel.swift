import Foundation
import Observation

/// Root app state: owns the connection config, the live ``SupacodeClient``, and
/// connection status. Persists the non-secret config in `UserDefaults` and the
/// secret in the Keychain.
@MainActor
@Observable
final class AppModel {
  enum Status: Equatable {
    case disconnected
    case connecting
    case connected
    case failed(String)
  }

  private static let configKey = "supacode.remote.config"

  var config: ConnectionConfig
  /// Held only in memory + Keychain; never written to `UserDefaults`.
  var secretInput: String = ""

  private(set) var status: Status = .disconnected
  private(set) var client: SupacodeClient?

  init() {
    if let data = UserDefaults.standard.data(forKey: Self.configKey),
      let saved = try? JSONDecoder().decode(ConnectionConfig.self, from: data)
    {
      config = saved
      secretInput = KeychainStore.load(account: saved.keychainAccount) ?? ""
    } else {
      config = ConnectionConfig()
    }
  }

  var isConnected: Bool {
    if case .connected = status { return true }
    return false
  }

  // MARK: - Persistence.

  func persistConfig() {
    if let data = try? JSONEncoder().encode(config) {
      UserDefaults.standard.set(data, forKey: Self.configKey)
    }
  }

  /// Persist both the non-secret config and the secret (password / key) on every
  /// edit, so connection details survive app restarts — including a hard kill
  /// from Xcode during fast iteration, not just a successful `connect()`.
  ///
  /// Re-saving the secret here (under the current `keychainAccount`) keeps it in
  /// sync when host/username/port change, so it always reloads on next launch.
  /// Convenience over security — deliberately stores the password locally.
  func persist() {
    persistConfig()
    KeychainStore.save(secretInput, account: config.keychainAccount)
  }

  // MARK: - Connection.

  func connect() async {
    guard config.isComplete else {
      status = .failed("Fill in host and username first.")
      return
    }
    status = .connecting
    persist()
    RemoteLog.connection.notice(
      "connect requested → \(self.config.username, privacy: .public)@\(self.config.host, privacy: .public):\(self.config.port, privacy: .public) cli=\(self.config.cliPath, privacy: .public) loginShell=\(self.config.useLoginShell, privacy: .public)"
    )

    let secret: ConnectionSecret =
      switch config.authKind {
      case .password: .password(secretInput)
      case .privateKeyRSA: .privateKeyRSA(secretInput)
      }

    let runner = SSHCommandRunner(config: config, secret: secret)
    let client = SupacodeClient(runner: runner, config: config)
    do {
      try await client.connect()
      try await client.ping()
      self.client = client
      status = .connected
      RemoteLog.connection.notice("connected (SSH + supacode ping ok)")
    } catch {
      await client.disconnect()
      self.client = nil
      let message = (error as? RemoteError)?.errorDescription ?? error.localizedDescription
      status = .failed(message)
      RemoteLog.connection.error("connect failed: \(message, privacy: .public)")
    }
  }

  func disconnect() async {
    await client?.disconnect()
    client = nil
    status = .disconnected
  }

  /// Builds a *separate* client on its own SSH connection for a long-lived
  /// stream (`surface watch`), so the live mirror can be torn down independently
  /// of the main command connection — and so a blocked stream never stalls
  /// command sends. Returns nil if the connection isn't configured.
  func makeStreamingClient() -> SupacodeClient? {
    guard config.isComplete else { return nil }
    let secret: ConnectionSecret =
      switch config.authKind {
      case .password: .password(secretInput)
      case .privateKeyRSA: .privateKeyRSA(secretInput)
      }
    let runner = SSHCommandRunner(config: config, secret: secret)
    return SupacodeClient(runner: runner, config: config)
  }
}
