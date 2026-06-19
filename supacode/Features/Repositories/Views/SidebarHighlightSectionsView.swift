import ComposableArchitecture
import Sharing
import SupacodeSettingsShared
import SwiftUI

/// Pinned / Active highlight section renderer. Receives an already-ordered
/// row ID list from `SidebarStructure` and just lays it out; no per-leaf
/// classification or sort runs here. The Active section is independently
/// collapsible (`@Shared(.sidebarActiveHighlightCollapsed)`) and carries a
/// stronger divider beneath it so the hoisted rows read as separate from the
/// project list below.
struct SidebarHighlightSection: View {
  let kind: SidebarStructure.HighlightKind
  let rowIDs: [Worktree.ID]
  let store: StoreOf<RepositoriesFeature>
  let terminalManager: WorktreeTerminalManager
  let selectedWorktreeIDs: Set<Worktree.ID>
  let repositoryHighlightByID: [Repository.ID: SidebarHighlightRepoTag]
  /// Hint string to render in the row's trailing slot, keyed by `Worktree.ID`.
  /// Empty when Cmd isn't pressed; the caller builds it once for the whole
  /// composed hotkey order.
  let shortcutHintByID: [Worktree.ID: String]
  @Shared(.sidebarActiveHighlightCollapsed) private var activeCollapsed: Bool

  var body: some View {
    switch kind {
    case .active:
      Section(isExpanded: activeExpansionBinding) {
        rows
        SidebarHighlightDividerRow()
      } header: {
        header
      }
    case .pinned:
      Section {
        rows
      } header: {
        header
      }
    }
  }

  @ViewBuilder private var rows: some View {
    ForEach(rowIDs, id: \.self) { rowID in
      SidebarHighlightRow(
        rowID: rowID,
        store: store,
        terminalManager: terminalManager,
        selectedWorktreeIDs: selectedWorktreeIDs,
        repositoryHighlightByID: repositoryHighlightByID,
        shortcutHint: shortcutHintByID[rowID]
      )
    }
  }

  private var header: some View {
    HStack(spacing: 4) {
      Text(kind.title)
      SidebarHighlightHeaderDot(color: kind.indicatorColor)
    }
  }

  private var activeExpansionBinding: Binding<Bool> {
    Binding(
      get: { !activeCollapsed },
      set: { isExpanded in $activeCollapsed.withLock { $0 = !isExpanded } }
    )
  }
}

/// Bolder rule rendered as the Active section's last row, separating the
/// hoisted highlight rows from the repository list below. Non-selectable.
private struct SidebarHighlightDividerRow: View {
  var body: some View {
    Rectangle()
      .fill(.tertiary)
      .frame(height: 2)
      .listRowInsets(EdgeInsets(top: 4, leading: 10, bottom: 4, trailing: 10))
      .listRowSeparator(.hidden)
      .selectionDisabled()
      .moveDisabled(true)
      .accessibilityHidden(true)
  }
}

extension SidebarStructure.HighlightKind {
  fileprivate var indicatorColor: Color {
    switch self {
    case .pinned: .orange
    case .active: .blue
    }
  }
}

private struct SidebarHighlightHeaderDot: View {
  let color: Color
  @Environment(\.pixelLength) private var pixelLength

  var body: some View {
    Circle()
      .fill(color.opacity(0.6))
      .overlay(Circle().stroke(color, lineWidth: pixelLength))
      .frame(width: 6, height: 6)
      .accessibilityHidden(true)
  }
}

/// Single highlight-section row. Resolves its repo identity via per-leaf
/// scope so observation stays bounded to the leaf, then forwards into
/// `SidebarItemRow` for the actual draw. Extracted as a struct so each row
/// gets its own SwiftUI identity (per "view subviews as structs").
private struct SidebarHighlightRow: View {
  let rowID: SidebarItemID
  @Bindable var store: StoreOf<RepositoriesFeature>
  let terminalManager: WorktreeTerminalManager
  let selectedWorktreeIDs: Set<Worktree.ID>
  let repositoryHighlightByID: [Repository.ID: SidebarHighlightRepoTag]
  let shortcutHint: String?

  var body: some View {
    let highlight =
      store.scope(state: \.sidebarItems[id: rowID], action: \.sidebarItems[id: rowID])
      .flatMap { repositoryHighlightByID[$0.state.repositoryID] }
    SidebarItemRow(
      rowID: rowID,
      store: store,
      terminalManager: terminalManager,
      selectedWorktreeIDs: selectedWorktreeIDs,
      isRepositoryRemoving: false,
      hideSubtitle: false,
      moveMode: .alwaysDisabled,
      shortcutHint: shortcutHint,
      highlightSubtitle: highlight
    )
  }
}
