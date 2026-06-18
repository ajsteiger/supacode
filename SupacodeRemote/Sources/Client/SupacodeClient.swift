import Foundation

/// High-level wrapper over the `supacode` CLI, executed on a remote machine via
/// a ``RemoteCommandRunner``.
///
/// Every method maps to a `supacode` subcommand. Read methods parse list output
/// into model types; action methods run for their side effect and surface the
/// remote error on failure.
final class SupacodeClient: Sendable {
  private let runner: RemoteCommandRunner
  private let config: ConnectionConfig

  init(runner: RemoteCommandRunner, config: ConnectionConfig) {
    self.runner = runner
    self.config = config
  }

  // MARK: - Command construction.

  /// Builds the full remote command line for a `supacode` invocation. When
  /// `useLoginShell` is set the call is wrapped in `zsh -lc '…'` so the user's
  /// `PATH` (and therefore a bare `supacode`) resolves on a non-interactive SSH
  /// session.
  func command(for arguments: [String]) -> String {
    let supacode = ShellQuote.line([config.cliPath] + arguments)
    guard config.useLoginShell else { return supacode }
    return "zsh -lc \(ShellQuote.quote(supacode))"
  }

  @discardableResult
  private func run(_ arguments: [String]) async throws -> String {
    try await runner.run(command(for: arguments)).output
  }

  // MARK: - Connection lifecycle.

  func connect() async throws {
    try await runner.connect()
  }

  func disconnect() async {
    await runner.close()
  }

  /// Cheap round-trip used to validate a freshly-made connection.
  func ping() async throws {
    _ = try await run(["--help"])
  }

  // MARK: - Live mirror.

  /// Streams a surface's screen as newline-delimited JSON frames (see
  /// ``TerminalFrame``) over a long-lived SSH channel. The caller decodes the
  /// frames and applies them to a local grid. Runs until the surface closes or
  /// the connection is torn down (``disconnect()``).
  func watchSurface(worktree: String, surface: String) async throws
    -> AsyncThrowingStream<String, Error>
  {
    try await runner.stream(
      command(for: ["surface", "watch", "--worktree", worktree, "--surface", surface]))
  }

  // MARK: - Reads.

  func listRepos() async throws -> [Repo] {
    CLIOutputParser.repos(try await run(["repo", "list"]))
  }

  func listWorktrees(focusedOnly: Bool = false) async throws -> [Worktree] {
    var args = ["worktree", "list"]
    if focusedOnly { args.append("--focused") }
    return CLIOutputParser.worktrees(try await run(args))
  }

  func listTabs(worktree: String) async throws -> [Tab] {
    CLIOutputParser.tabs(try await run(["tab", "list", "--worktree", worktree]))
  }

  func listSurfaces(worktree: String, tab: String) async throws -> [Surface] {
    CLIOutputParser.surfaces(
      try await run(["surface", "list", "--worktree", worktree, "--tab", tab])
    )
  }

  func listScripts(worktree: String) async throws -> [Script] {
    CLIOutputParser.scripts(try await run(["worktree", "script", "list", "--worktree", worktree]))
  }

  // MARK: - Worktree actions.

  func focusWorktree(_ id: String) async throws {
    try await run(["worktree", "focus", "--worktree", id])
  }

  func runScript(worktree: String, script: String? = nil) async throws {
    var args = ["worktree", "run", "--worktree", worktree]
    if let script { args += ["--script", script] }
    try await run(args)
  }

  func stopScript(worktree: String, script: String? = nil) async throws {
    var args = ["worktree", "stop", "--worktree", worktree]
    if let script { args += ["--script", script] }
    try await run(args)
  }

  func pinWorktree(_ id: String) async throws {
    try await run(["worktree", "pin", "--worktree", id])
  }

  func unpinWorktree(_ id: String) async throws {
    try await run(["worktree", "unpin", "--worktree", id])
  }

  func archiveWorktree(_ id: String) async throws {
    try await run(["worktree", "archive", "--worktree", id])
  }

  func unarchiveWorktree(_ id: String) async throws {
    try await run(["worktree", "unarchive", "--worktree", id])
  }

  func deleteWorktree(_ id: String) async throws {
    try await run(["worktree", "delete", "--worktree", id])
  }

  // MARK: - Tab actions.

  func focusTab(worktree: String, tab: String) async throws {
    try await run(["tab", "focus", "--worktree", worktree, "--tab", tab])
  }

  /// Creates a new tab and returns the new tab's UUID (printed by the CLI).
  @discardableResult
  func newTab(worktree: String, input: String? = nil) async throws -> String {
    var args = ["tab", "new", "--worktree", worktree]
    if let input { args += ["--input", input] }
    return try await run(args).trimmingCharacters(in: .whitespacesAndNewlines)
  }

  func closeTab(worktree: String, tab: String) async throws {
    try await run(["tab", "close", "--worktree", worktree, "--tab", tab])
  }

  // MARK: - Surface actions.

  func focusSurface(worktree: String, tab: String, surface: String) async throws {
    try await run(["surface", "focus", "--worktree", worktree, "--tab", tab, "--surface", surface])
  }

  /// Sends `input` to a surface. This is the core "remote control" primitive —
  /// it types a command / keystrokes into the agent's terminal.
  func sendInput(worktree: String, tab: String, surface: String, input: String) async throws {
    try await run([
      "surface", "focus",
      "--worktree", worktree, "--tab", tab, "--surface", surface,
      "--input", input,
    ])
  }

  /// Splits a surface and returns the new surface's UUID.
  @discardableResult
  func splitSurface(
    worktree: String,
    tab: String,
    surface: String,
    direction: SplitDirection? = nil,
    input: String? = nil
  ) async throws -> String {
    var args = ["surface", "split", "--worktree", worktree, "--tab", tab, "--surface", surface]
    if let direction { args += ["--direction", direction.rawValue] }
    if let input { args += ["--input", input] }
    return try await run(args).trimmingCharacters(in: .whitespacesAndNewlines)
  }

  func closeSurface(worktree: String, tab: String, surface: String) async throws {
    try await run(["surface", "close", "--worktree", worktree, "--tab", tab, "--surface", surface])
  }

  // MARK: - Repo actions.

  func bringToFront() async throws {
    try await run(["open"])
  }

  func openRepo(path: String) async throws {
    try await run(["repo", "open", path])
  }

  func newWorktree(
    repo: String,
    branch: String? = nil,
    base: String? = nil,
    fetch: Bool = false,
    name: String? = nil
  ) async throws {
    var args = ["repo", "worktree-new", "--repo", repo]
    if let branch { args += ["--branch", branch] }
    if let base { args += ["--base", base] }
    if fetch { args.append("--fetch") }
    if let name { args += ["--name", name] }
    try await run(args)
  }
}
