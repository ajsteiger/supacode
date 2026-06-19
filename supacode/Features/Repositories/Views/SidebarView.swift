import ComposableArchitecture
import Sharing
import SupacodeSettingsShared
import SwiftUI

struct SidebarView: View {
  @Bindable var store: StoreOf<RepositoriesFeature>
  let terminalManager: WorktreeTerminalManager
  let onCaptureIdea: () -> Void
  @Shared(.settingsFile) private var settingsFile

  var body: some View {
    let state = store.state
    let effectiveSelectedRows = state.effectiveSidebarSelectedRows
    let confirmAlert = state.confirmWorktreeAlert
    let archiveTargets =
      effectiveSelectedRows
      .filter { $0.lifecycle == .idle && !$0.isMainWorktree }
      .map {
        RepositoriesFeature.ArchiveWorktreeTarget(
          worktreeID: $0.id,
          repositoryID: $0.repositoryID
        )
      }
    let deleteTargets =
      effectiveSelectedRows
      .filter { $0.lifecycle == .idle }
      .map {
        RepositoriesFeature.DeleteWorktreeTarget(
          worktreeID: $0.id,
          repositoryID: $0.repositoryID
        )
      }
    let openRepo = AppShortcuts.openRepository.effective(from: settingsFile.global.shortcutOverrides)
    let captureIdea = AppShortcuts.captureIdea.effective(from: settingsFile.global.shortcutOverrides)

    return SidebarListView(
      store: store,
      terminalManager: terminalManager
    )
    .toolbar {
      ToolbarItem(placement: .primaryAction) {
        Button {
          onCaptureIdea()
        } label: {
          Label {
            Text("Idea")
          } icon: {
            Image(systemName: "lightbulb")
              .accessibilityHidden(true)
          }
        }
        .labelStyle(.iconOnly)
        .help("Capture Idea (\(captureIdea?.display ?? "none"))")
      }
      ToolbarItem(placement: .primaryAction) {
        Button {
          store.send(.setOpenPanelPresented(true))
        } label: {
          Label {
            Text("Add…")
          } icon: {
            Image(systemName: "folder.badge.plus")
              .offset(y: -1)
              .accessibilityHidden(true)
          }
        }
        .labelStyle(.iconOnly)
        .help("Add Repository or Folder (\(openRepo?.display ?? "none"))")
      }
    }
    .focusedSceneAction(
      \.confirmWorktreeAction,
      enabled: confirmAlert != nil,
      token: confirmAlert
    ) {
      if let alert = confirmAlert {
        store.send(.alert(.presented(alert)))
      }
    }
    .focusedAction(
      \.archiveWorktreeAction,
      enabled: !archiveTargets.isEmpty,
      token: archiveTargets
    ) {
      if archiveTargets.count == 1, let target = archiveTargets.first {
        store.send(.requestArchiveWorktree(target.worktreeID, target.repositoryID))
      } else {
        store.send(.requestArchiveWorktrees(archiveTargets))
      }
    }
    .focusedAction(
      \.deleteWorktreeAction,
      enabled: !deleteTargets.isEmpty,
      token: deleteTargets
    ) {
      store.send(.requestDeleteSidebarItems(deleteTargets))
    }
  }
}
