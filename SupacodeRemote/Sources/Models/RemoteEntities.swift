import Foundation

/// A repository known to the running Supacode instance (`supacode repo list`).
struct Repo: Identifiable, Hashable, Sendable {
  let id: String
}

/// A worktree (`supacode worktree list`). `focused` mirrors the underline the
/// CLI applies to the currently-focused row.
struct Worktree: Identifiable, Hashable, Sendable {
  let id: String
  let focused: Bool
}

/// A terminal tab inside a worktree (`supacode tab list`).
struct Tab: Identifiable, Hashable, Sendable {
  let id: String
  let focused: Bool
}

/// A terminal surface inside a tab (`supacode surface list`).
struct Surface: Identifiable, Hashable, Sendable {
  let id: String
  let focused: Bool
}

/// A user-defined script (`supacode worktree script list`), printed as
/// `<uuid>\t<kind>\t<displayName>`.
struct Script: Identifiable, Hashable, Sendable {
  let id: String
  let kind: String
  let name: String
  /// Underlined in CLI output when an instance is currently running.
  let running: Bool
}

enum SplitDirection: String, CaseIterable, Sendable {
  case horizontal = "h"
  case vertical = "v"
}
