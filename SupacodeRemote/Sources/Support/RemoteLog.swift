import OSLog

/// Unified-logging channels for the remote transport.
///
/// Read them back on a Mac with the iPhone tethered:
/// ```
/// log collect --device-udid <UDID> --last 5m --output /tmp/remote.logarchive
/// log show /tmp/remote.logarchive --predicate 'subsystem == "com.ajsteiger.SupacodeRemote"' --info --debug
/// ```
/// or live: `log stream --device --predicate 'subsystem == "com.ajsteiger.SupacodeRemote"'`.
enum RemoteLog {
  static let subsystem = "com.ajsteiger.SupacodeRemote"

  /// SSH transport: connection handshake and command execution.
  static let ssh = Logger(subsystem: subsystem, category: "ssh")
  /// High-level connection lifecycle driven from `AppModel`.
  static let connection = Logger(subsystem: subsystem, category: "connection")
}
