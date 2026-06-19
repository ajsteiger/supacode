import Foundation

/// Display helpers for the percent-encoded path IDs the CLI socket returns.
///
/// The macOS app percent-encodes repo/worktree path IDs (so they survive as
/// single shell-safe tokens over SSH); the raw `id` must be kept verbatim for
/// commands, but is unreadable in the UI (`/Users/me/My%20Repo`). These turn it
/// back into something human-friendly for display only.
enum RemoteDisplayName {
  /// Full percent-decoded path.
  static func full(_ id: String) -> String {
    id.removingPercentEncoding ?? id
  }

  /// Percent-decoded last path component (the repo / worktree folder name).
  static func leaf(_ id: String) -> String {
    let decoded = full(id)
    let trimmed = decoded.hasSuffix("/") ? String(decoded.dropLast()) : decoded
    let leaf = trimmed.split(separator: "/").last.map(String.init) ?? trimmed
    return leaf.isEmpty ? decoded : leaf
  }
}

/// A repository known to the running Supacode instance (`supacode repo list`).
struct Repo: Identifiable, Hashable, Sendable {
  let id: String

  /// Human-readable repo folder name (percent-decoded). Display only.
  var displayName: String { RemoteDisplayName.leaf(id) }
  /// Full percent-decoded path. Display only.
  var fullPath: String { RemoteDisplayName.full(id) }
}

/// A worktree (`supacode worktree list`). `focused` mirrors the underline the
/// CLI applies to the currently-focused row. `repo` is the owning repository's
/// percent-encoded path and `branch` the worktree's git branch (empty for
/// older Mac apps that don't emit the columns).
struct Worktree: Identifiable, Hashable, Sendable {
  let id: String
  let focused: Bool
  var repo: String = ""
  var branch: String = ""

  /// The worktree's git branch, falling back to the folder name (older Mac
  /// apps, or detached worktrees). This is the row's primary label.
  var displayName: String {
    branch.isEmpty ? RemoteDisplayName.leaf(id) : branch
  }
  /// Human-readable owning-repository (project) name, or nil when unknown.
  var projectName: String? {
    repo.isEmpty ? nil : RemoteDisplayName.leaf(repo)
  }
  /// "project / branch" when the project is known, else just the branch.
  var qualifiedName: String {
    guard let projectName else { return displayName }
    return "\(projectName) / \(displayName)"
  }
  /// Full percent-decoded path. Display only.
  var fullPath: String { RemoteDisplayName.full(id) }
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
