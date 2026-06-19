import SupacodeSettingsShared
import SwiftUI

struct RepoSectionHeaderView: View {
  let name: String
  let customTitle: String?
  let color: RepositoryColor?
  let isRemoving: Bool
  /// Number of active-stream sessions inside this repo. Surfaced as a badge so
  /// a collapsed repo advertises work in flight; pass `0` to hide it.
  var activeCount: Int = 0

  private var displayName: String {
    Repository.sidebarDisplayName(custom: customTitle, fallback: name)
  }

  var body: some View {
    HStack(spacing: 6) {
      Capsule()
        .fill(color?.color ?? .secondary)
        .frame(width: 3, height: 12)
        .accessibilityHidden(true)
      Text(displayName).foregroundStyle(color?.color ?? .secondary)
      if isRemoving {
        ProgressView()
          .controlSize(.small)
          .accessibilityLabel("Removing repository")
      }
      if activeCount > 0 {
        Spacer(minLength: 4)
        RepoActivityBadge(count: activeCount)
      }
    }
  }
}

/// Compact "N active" indicator shown in a collapsed repo header.
private struct RepoActivityBadge: View {
  let count: Int

  var body: some View {
    HStack(spacing: 3) {
      Circle()
        .fill(.blue)
        .frame(width: 6, height: 6)
      Text("\(count)")
        .font(.caption2)
        .monospacedDigit()
        .foregroundStyle(.secondary)
    }
    .accessibilityLabel("\(count) active session\(count == 1 ? "" : "s")")
  }
}
