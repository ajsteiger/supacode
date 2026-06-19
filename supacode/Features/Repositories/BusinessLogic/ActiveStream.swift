import ComposableArchitecture
import Foundation
import OrderedCollections
import SupacodeSettingsShared

/// Coarse status a chip in the active-sessions strip renders. Derived from the
/// row's live `SidebarActiveClassification`; `.done` is a terminal state the
/// reducer assigns when a previously-active row stops classifying.
enum ActiveStreamStatus: Equatable, Sendable {
  /// Agent is waiting on the user — the "needs attention" trigger that jumps a
  /// chip to the front.
  case awaiting
  /// Agent / script is actively working (spinning). Keeps its place.
  case running
  /// Was active, now idle. Persists at the front until clicked / dismissed.
  case done

  /// Map a live classification to a strip status. The four `awaiting*` buckets
  /// are the ones where `hasAwaiting` was true; everything else is treated as
  /// ongoing work for ordering purposes.
  static func from(_ classification: SidebarActiveClassification) -> ActiveStreamStatus {
    switch classification {
    case .unreadAwaitingRunning, .unreadAwaiting, .awaitingRunning, .awaiting:
      return .awaiting
    case .unreadAgentRunning, .unreadAgent, .unreadRunning, .agentRunning, .agent, .running:
      return .running
    }
  }
}

/// Per-session bookkeeping for the active-sessions strip. Lives in reducer state
/// (not per-leaf `SidebarItemFeature.State`) so recency tracking never feeds the
/// `affectsSidebarStructure` recompute path. `sortSequence` is a monotonic
/// recency key (higher = more recent = leftmost) rather than a wall-clock
/// timestamp: the strip only needs relative ordering, and a counter keeps the
/// whole thing deterministic without a date dependency.
struct ActiveStreamEntry: Equatable, Sendable {
  var status: ActiveStreamStatus
  var sortSequence: Int
  /// User clicked / dismissed the chip. Suppresses render until a fresh
  /// bump-worthy transition (awaiting / re-activation) clears it.
  var dismissed: Bool
}

/// View-ready, pre-sorted projection the strip renders. Mirrors the
/// `SidebarStructure` contract: the reducer caches this and the view does no
/// computation. `sortSequence` is part of `Equatable` so a reorder invalidates
/// the cache even when membership is unchanged.
struct ActiveStreamChip: Identifiable, Equatable, Sendable {
  let id: Worktree.ID
  let label: String
  let repoTag: SidebarHighlightRepoTag?
  let status: ActiveStreamStatus
  let sortSequence: Int
}

extension RepositoriesFeature.State {
  /// Maintain `activeStream` + the sorted `activeStripChips` projection by
  /// diffing the previous per-session status against the live classification.
  ///
  /// Recency rules (`sortSequence` only bumps on a notable transition, so a
  /// merely-running chip keeps its place while attention / done jumps front):
  /// - new active row → insert with a fresh sequence (enters at the front)
  /// - any status → `.awaiting` → bump (needs attention)
  /// - `.done` → active again → bump (re-activation)
  /// - active → no longer classifies → mark `.done` + bump (finished)
  /// - running tick with unchanged status → no bump (holds position)
  ///
  /// Called from `applyCacheRecomputes` when an action returns `.activeStream`.
  @MainActor
  mutating func updateActiveStreamIfChanged() {
    // Valid candidates = same filter the Active highlight section uses
    // (non-archived, non-terminating, non-orphan). Distinguishing "valid
    // candidate that stopped classifying" (→ done) from "row removed /
    // archived / terminating" (→ drop) is why we track the set explicitly.
    let (candidateIDs, liveClassification) = activeStreamCandidates()

    var stream = activeStream
    var sequence = activeStreamSequence

    // Reconcile existing entries.
    for (id, entry) in stream {
      guard candidateIDs.contains(id) else {
        // Removed / archived / terminating — drop entirely.
        stream[id] = nil
        continue
      }
      stream[id] = Self.reconciledEntry(entry, classification: liveClassification[id], sequence: &sequence)
    }

    // Insert brand-new active rows at the front.
    for id in sidebarItems.ids where stream[id] == nil {
      guard let classification = liveClassification[id] else { continue }
      sequence += 1
      stream[id] = ActiveStreamEntry(
        status: ActiveStreamStatus.from(classification),
        sortSequence: sequence,
        dismissed: false
      )
    }

    let chips = buildActiveStripChips(from: stream)

    if stream != activeStream { activeStream = stream }
    if sequence != activeStreamSequence { activeStreamSequence = sequence }
    if chips != activeStripChips { activeStripChips = chips }
  }

  /// Active-stream candidate set + their live classifications. A candidate is a
  /// row eligible to appear in the strip (non-archived, non-terminating,
  /// non-orphan); it carries a classification only while actually active.
  @MainActor
  private func activeStreamCandidates() -> (
    ids: Set<Worktree.ID>, live: [Worktree.ID: SidebarActiveClassification]
  ) {
    let archived = archivedWorktreeIDSet
    var candidateIDs: Set<Worktree.ID> = []
    var liveClassification: [Worktree.ID: SidebarActiveClassification] = [:]
    for id in sidebarItems.ids {
      guard !archived.contains(id) else { continue }
      guard let item = sidebarItems[id: id] else { continue }
      guard !item.lifecycle.isTerminating else { continue }
      guard !item.isMissing else { continue }
      candidateIDs.insert(id)
      if let classification = SidebarActiveClassification.classify(item) {
        liveClassification[id] = classification
      }
    }
    return (candidateIDs, liveClassification)
  }

  /// Reconcile one still-eligible entry against its live classification,
  /// bumping `sequence` on a notable transition. Returns the updated entry, or
  /// `nil` to drop it (dismissed-and-idle). See `updateActiveStreamIfChanged`
  /// for the recency rules.
  private static func reconciledEntry(
    _ entry: ActiveStreamEntry,
    classification: SidebarActiveClassification?,
    sequence: inout Int
  ) -> ActiveStreamEntry? {
    guard let classification else {
      if entry.dismissed { return nil }  // Dismissed and now idle — drop.
      guard entry.status != .done else { return entry }  // Already done — hold.
      // Active → idle: jump to the front as a persistent "done" chip.
      sequence += 1
      return ActiveStreamEntry(status: .done, sortSequence: sequence, dismissed: false)
    }
    let newStatus = ActiveStreamStatus.from(classification)
    let reactivatingFromDone = entry.status == .done
    let enteringAwaiting = newStatus == .awaiting && entry.status != .awaiting
    var updated = entry
    if reactivatingFromDone || enteringAwaiting {
      sequence += 1
      updated.sortSequence = sequence
      updated.dismissed = false
    }
    updated.status = newStatus
    return updated
  }

  /// Build the sorted, dismissed-filtered projection. Newest sequence first
  /// (leftmost), stable id tie-break.
  private func buildActiveStripChips(
    from stream: [Worktree.ID: ActiveStreamEntry]
  ) -> [ActiveStreamChip] {
    var repoTagCache: [Repository.ID: SidebarHighlightRepoTag?] = [:]
    return
      stream
      .filter { !$0.value.dismissed }
      .sorted { lhs, rhs in
        if lhs.value.sortSequence != rhs.value.sortSequence {
          return lhs.value.sortSequence > rhs.value.sortSequence
        }
        return lhs.key < rhs.key
      }
      .compactMap { id, entry -> ActiveStreamChip? in
        guard let item = sidebarItems[id: id] else { return nil }
        let repoID = item.repositoryID
        let tag: SidebarHighlightRepoTag?
        if let cached = repoTagCache[repoID] {
          tag = cached
        } else {
          let resolved = highlightRepoTag(for: repoID)
          repoTagCache[repoID] = resolved
          tag = resolved
        }
        return ActiveStreamChip(
          id: id,
          label: item.branchName,
          repoTag: tag,
          status: entry.status,
          sortSequence: entry.sortSequence
        )
      }
  }

  /// Single-repo variant of `computeRepositoryHighlightTags`'s per-repo tag so
  /// strip chips render the same colored `repo · branch` identity the sidebar
  /// highlight rows use.
  func highlightRepoTag(for repoID: Repository.ID) -> SidebarHighlightRepoTag? {
    guard let repository = repositories[id: repoID] else { return nil }
    let section = sidebar.sections[repoID]
    return SidebarHighlightRepoTag(
      repoName: Repository.sidebarDisplayName(custom: section?.title, fallback: repository.name),
      repoColor: section?.color
    )
  }

  /// Count of rows currently surfaced in the active stream per repository, used
  /// by the collapsed repo header's activity indicator. Excludes dismissed
  /// entries so the header matches what the strip shows.
  var activeStreamCountByRepository: [Repository.ID: Int] {
    var counts: [Repository.ID: Int] = [:]
    for (id, entry) in activeStream where !entry.dismissed {
      guard let repoID = sidebarItems[id: id]?.repositoryID else { continue }
      counts[repoID, default: 0] += 1
    }
    return counts
  }
}
