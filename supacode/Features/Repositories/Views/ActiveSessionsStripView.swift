import ComposableArchitecture
import SupacodeSettingsShared
import SwiftUI

/// Horizontal stream of active sessions, mounted above the detail toolbar. A
/// dumb renderer over the reducer's pre-sorted `activeStripChips` cache (newest
/// event leftmost); all ordering / recency lives in `updateActiveStreamIfChanged`.
/// Hidden entirely when there are no chips.
struct ActiveSessionsStripView: View {
  let store: StoreOf<RepositoriesFeature>

  var body: some View {
    let chips = store.activeStripChips
    if !chips.isEmpty {
      ScrollView(.horizontal) {
        HStack(spacing: 8) {
          ForEach(chips) { chip in
            ActiveSessionChip(
              chip: chip,
              onTap: { store.send(.activeStripChipTapped(chip.id)) },
              onDismiss: { store.send(.activeStripChipDismissed(chip.id)) }
            )
          }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 6)
      }
      .scrollIndicators(.hidden)
      .background(.bar)
      .overlay(alignment: .bottom) { Divider() }
      .transition(.move(edge: .top).combined(with: .opacity))
    }
  }
}

/// One pill in the active-sessions strip. Tapping the body navigates to the
/// worktree (and clears the chip); the trailing ✕ dismisses without navigating.
private struct ActiveSessionChip: View {
  let chip: ActiveStreamChip
  let onTap: () -> Void
  let onDismiss: () -> Void

  var body: some View {
    HStack(spacing: 6) {
      Button(action: onTap) {
        HStack(spacing: 6) {
          ActiveSessionStatusIcon(status: chip.status)
          if let repoColor = chip.repoTag?.repoColor {
            Circle()
              .fill(repoColor.color)
              .frame(width: 6, height: 6)
              .accessibilityHidden(true)
          }
          Text(chip.label)
            .font(.callout)
            .monospaced()
            .lineLimit(1)
          if let repoName = chip.repoTag?.repoName {
            Text(repoName)
              .font(.caption)
              .foregroundStyle(.secondary)
              .lineLimit(1)
          }
        }
      }
      .buttonStyle(.plain)
      .help(helpText)

      Button(action: onDismiss) {
        Image(systemName: "xmark")
          .font(.caption2)
          .foregroundStyle(.secondary)
          .accessibilityHidden(true)
      }
      .buttonStyle(.plain)
      .help("Dismiss")
      .accessibilityLabel("Dismiss")
    }
    .padding(.leading, 10)
    .padding(.trailing, 8)
    .padding(.vertical, 5)
    .background(.quaternary, in: Capsule())
    .overlay(Capsule().stroke(strokeStyle, lineWidth: 1))
  }

  private var helpText: String {
    let repo = chip.repoTag?.repoName
    let target = repo.map { "\($0) · \(chip.label)" } ?? chip.label
    switch chip.status {
    case .awaiting: return "\(target) is waiting for input — click to go there"
    case .running: return "\(target) is running — click to go there"
    case .done: return "\(target) finished — click to go there"
    }
  }

  /// Awaiting sessions get a colored ring so the "needs attention" chip reads
  /// strongest; running / done stay neutral.
  private var strokeStyle: AnyShapeStyle {
    switch chip.status {
    case .awaiting: AnyShapeStyle(Color.orange)
    case .running, .done: AnyShapeStyle(.separator)
    }
  }
}

private struct ActiveSessionStatusIcon: View {
  let status: ActiveStreamStatus

  var body: some View {
    switch status {
    case .awaiting:
      Image(systemName: "bell.badge.fill")
        .font(.caption)
        .foregroundStyle(.orange)
        .symbolRenderingMode(.hierarchical)
        .accessibilityHidden(true)
    case .running:
      ProgressView()
        .controlSize(.small)
    case .done:
      Image(systemName: "checkmark.circle.fill")
        .font(.caption)
        .foregroundStyle(.green)
        .accessibilityHidden(true)
    }
  }
}
