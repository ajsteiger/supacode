import Foundation

/// Non-secret connection settings. Persisted in `UserDefaults`.
///
/// The secret (password or private key) is never stored here — it lives in the
/// Keychain, keyed by ``ConnectionConfig/keychainAccount``.
struct ConnectionConfig: Codable, Equatable, Sendable {
  enum AuthKind: String, Codable, CaseIterable, Sendable {
    case password
    case privateKeyRSA
  }

  /// Hostname or IP. For Tailscale this is typically the MagicDNS name
  /// (e.g. `my-mac.tailnet-name.ts.net`) or the `100.x.y.z` tailnet address.
  var host: String
  var port: Int
  var username: String
  var authKind: AuthKind

  /// Path (or bare name) of the `supacode` CLI on the remote machine.
  /// Defaults to `supacode`, resolved through a login shell so the user's
  /// `PATH` is honored.
  var cliPath: String

  /// Run the CLI through a login shell (`zsh -lc`) so `PATH`/profile is loaded.
  /// A GUI macOS app's environment is not inherited over a non-interactive SSH
  /// session, so this defaults to `true`.
  var useLoginShell: Bool

  init(
    host: String = "",
    port: Int = 22,
    username: String = "",
    authKind: AuthKind = .password,
    cliPath: String = "supacode",
    useLoginShell: Bool = true
  ) {
    self.host = host
    self.port = port
    self.username = username
    self.authKind = authKind
    self.cliPath = cliPath
    self.useLoginShell = useLoginShell
  }

  /// Stable identity used to file the secret in the Keychain.
  var keychainAccount: String {
    "\(username)@\(host):\(port)"
  }

  var isComplete: Bool {
    !host.trimmingCharacters(in: .whitespaces).isEmpty
      && !username.trimmingCharacters(in: .whitespaces).isEmpty
      && port > 0
  }
}

/// The secret half of a connection, kept out of `Codable` persistence.
enum ConnectionSecret: Sendable {
  /// Plain password for `passwordBased` auth.
  case password(String)
  /// OpenSSH-format RSA private key text (the contents of an `id_rsa` file).
  case privateKeyRSA(String)
}
