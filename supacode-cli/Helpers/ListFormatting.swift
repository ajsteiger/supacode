/// ANSI formatting for list output.
nonisolated func formatListLine(_ text: String, focused: Bool) -> String {
  focused ? "\u{1B}[4m\(text)\u{1B}[0m" : text
}

/// Formats a script row from the `scripts` query as tab-separated
/// columns: `<uuid>\t<kind>\t<displayName>`. Running scripts are
/// underlined so humans can spot them at a glance. Tabs and newlines
/// embedded in user-editable names are replaced with spaces so they
/// cannot corrupt the column layout when piped to other tools.
nonisolated func formatScriptListLine(_ row: [String: String], running: Bool) -> String {
  let id = sanitizeColumnValue(row["id"] ?? "")
  let kind = sanitizeColumnValue(row["kind"] ?? "")
  let name = sanitizeColumnValue(row["displayName"] ?? row["name"] ?? "")
  let line = "\(id)\t\(kind)\t\(name)"
  return formatListLine(line, focused: running)
}

/// Formats a worktree row from the `worktrees` query as tab-separated
/// columns: `<id>\t<repo>\t<branch>`. `id` and `repo` are percent-encoded
/// paths (single shell-safe tokens); `branch` is the worktree's git branch
/// (or folder name when detached). The focused worktree is underlined. Keeping
/// `id` first preserves `cut -f1`-style consumers.
nonisolated func formatWorktreeListLine(_ row: [String: String], focused: Bool) -> String {
  let id = sanitizeColumnValue(row["id"] ?? "")
  let repo = sanitizeColumnValue(row["repo"] ?? "")
  let branch = sanitizeColumnValue(row["name"] ?? "")
  return formatListLine("\(id)\t\(repo)\t\(branch)", focused: focused)
}

private nonisolated func sanitizeColumnValue(_ value: String) -> String {
  value.replacing("\t", with: " ").replacing("\n", with: " ").replacing("\r", with: " ")
}
