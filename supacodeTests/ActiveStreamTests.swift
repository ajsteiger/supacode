import ComposableArchitecture
import Foundation
import IdentifiedCollections
import SupacodeSettingsShared
import Testing

@testable import supacode

/// Unit coverage for the active-sessions strip projection
/// (`RepositoriesFeature.State.updateActiveStreamIfChanged`). Recency uses a
/// monotonic `sortSequence` (no wall clock), so these drive transitions by
/// mutating leaf flags and re-running the recompute — fully deterministic, no
/// `Task.sleep` / date dependency.
@MainActor
struct ActiveStreamTests {
  // MARK: - Helpers.

  /// A reconciled repo with `main` + two feature worktrees, ready to drive.
  private struct Fixture {
    var state: RepositoriesFeature.State
    let idA: Worktree.ID
    let idB: Worktree.ID
  }

  private func makeWorktree(id: String, name: String, repoRoot: URL) -> Worktree {
    Worktree(
      id: id,
      name: name,
      detail: "",
      workingDirectory: URL(fileURLWithPath: id),
      repositoryRootURL: repoRoot
    )
  }

  private func makeMainWorktree(repoRoot: URL) -> Worktree {
    Worktree(
      id: repoRoot.path(percentEncoded: false),
      name: "main",
      detail: "",
      workingDirectory: repoRoot,
      repositoryRootURL: repoRoot
    )
  }

  /// A repo with `main` + two feature worktrees (alpha, bravo), reconciled and ready.
  private func makeFixture() -> Fixture {
    let repoRoot = URL(fileURLWithPath: "/tmp/repo")
    let main = makeMainWorktree(repoRoot: repoRoot)
    let alpha = makeWorktree(id: "/tmp/repo/a", name: "alpha", repoRoot: repoRoot)
    let bravo = makeWorktree(id: "/tmp/repo/b", name: "bravo", repoRoot: repoRoot)
    let repository = Repository(
      id: repoRoot.path(percentEncoded: false),
      rootURL: repoRoot,
      name: "repo",
      worktrees: IdentifiedArray(uniqueElements: [main, alpha, bravo])
    )
    var state = RepositoriesFeature.State(reconciledRepositories: [repository])
    state.isInitialLoadComplete = true
    return Fixture(state: state, idA: alpha.id, idB: bravo.id)
  }

  private func startRunning(_ state: inout RepositoriesFeature.State, _ id: Worktree.ID) {
    state.sidebarItems[id: id]?.runningScripts.append(.init(id: UUID(), tint: .blue))
  }

  private func goIdle(_ state: inout RepositoriesFeature.State, _ id: Worktree.ID) {
    state.sidebarItems[id: id]?.runningScripts.removeAll()
    state.sidebarItems[id: id]?.agents = []
    state.sidebarItems[id: id]?.hasUnseenNotifications = false
  }

  private func goAwaiting(_ state: inout RepositoriesFeature.State, _ id: Worktree.ID) {
    state.sidebarItems[id: id]?.agents = [
      AgentPresenceFeature.AgentInstance(agent: .claude, activity: .awaitingInput)
    ]
  }

  // MARK: - Insert / status.

  @Test func newActiveRowEntersStreamAsRunning() {
    var fixture = makeFixture()
    startRunning(&fixture.state, fixture.idA)
    fixture.state.updateActiveStreamIfChanged()

    #expect(fixture.state.activeStripChips.map(\.id) == [fixture.idA])
    #expect(fixture.state.activeStripChips.first?.status == .running)
    #expect(fixture.state.activeStripChips.first?.label == "alpha")
  }

  @Test func awaitingRowEntersAsAwaiting() {
    var fixture = makeFixture()
    goAwaiting(&fixture.state, fixture.idA)
    fixture.state.updateActiveStreamIfChanged()

    #expect(fixture.state.activeStripChips.first?.status == .awaiting)
  }

  // MARK: - Recency transitions.

  @Test func awaitingTransitionJumpsToFront() {
    var fixture = makeFixture()
    startRunning(&fixture.state, fixture.idA)
    startRunning(&fixture.state, fixture.idB)
    fixture.state.updateActiveStreamIfChanged()
    // Both present; whichever is not currently front, push to awaiting.
    let backID = fixture.state.activeStripChips.last?.id
    #expect(backID != nil)

    goAwaiting(&fixture.state, backID!)
    fixture.state.updateActiveStreamIfChanged()

    #expect(fixture.state.activeStripChips.first?.id == backID)
    #expect(fixture.state.activeStripChips.first?.status == .awaiting)
  }

  @Test func runningTickDoesNotChangeOrder() {
    var fixture = makeFixture()
    startRunning(&fixture.state, fixture.idA)
    startRunning(&fixture.state, fixture.idB)
    fixture.state.updateActiveStreamIfChanged()
    let frontBefore = fixture.state.activeStripChips.first?.id
    let backID = fixture.state.activeStripChips.last?.id

    // A second running script on the back row keeps it running — no bump.
    startRunning(&fixture.state, backID!)
    fixture.state.updateActiveStreamIfChanged()

    #expect(fixture.state.activeStripChips.first?.id == frontBefore)
  }

  @Test func newestInsertIsLeftmost() {
    var fixture = makeFixture()
    // Insert alpha first, then bravo, in separate passes so sequence strictly orders them.
    startRunning(&fixture.state, fixture.idA)
    fixture.state.updateActiveStreamIfChanged()
    startRunning(&fixture.state, fixture.idB)
    fixture.state.updateActiveStreamIfChanged()

    #expect(fixture.state.activeStripChips.map(\.id) == [fixture.idB, fixture.idA])
  }

  @Test func finishedRowBecomesPersistentDoneChip() {
    var fixture = makeFixture()
    startRunning(&fixture.state, fixture.idA)
    fixture.state.updateActiveStreamIfChanged()

    goIdle(&fixture.state, fixture.idA)
    fixture.state.updateActiveStreamIfChanged()

    #expect(fixture.state.activeStripChips.map(\.id) == [fixture.idA])
    #expect(fixture.state.activeStripChips.first?.status == .done)
  }

  @Test func finishedRowJumpsToFront() {
    var fixture = makeFixture()
    startRunning(&fixture.state, fixture.idA)
    fixture.state.updateActiveStreamIfChanged()
    startRunning(&fixture.state, fixture.idB)
    fixture.state.updateActiveStreamIfChanged()
    // bravo is front, alpha is back. Finish alpha → it should jump ahead of still-running bravo.
    goIdle(&fixture.state, fixture.idA)
    fixture.state.updateActiveStreamIfChanged()

    #expect(fixture.state.activeStripChips.first?.id == fixture.idA)
    #expect(fixture.state.activeStripChips.first?.status == .done)
  }

  // MARK: - Dismiss / re-entry.

  @Test func dismissHidesChipButKeepsRunningEntry() {
    var fixture = makeFixture()
    startRunning(&fixture.state, fixture.idA)
    fixture.state.updateActiveStreamIfChanged()

    fixture.state.activeStream[fixture.idA]?.dismissed = true
    fixture.state.updateActiveStreamIfChanged()

    #expect(fixture.state.activeStripChips.isEmpty)
    // Still running under the hood, so the entry is retained to suppress re-insert.
    #expect(fixture.state.activeStream[fixture.idA]?.dismissed == true)
  }

  @Test func dismissedRowReentersOnAwaiting() {
    var fixture = makeFixture()
    startRunning(&fixture.state, fixture.idA)
    fixture.state.updateActiveStreamIfChanged()
    fixture.state.activeStream[fixture.idA]?.dismissed = true
    fixture.state.updateActiveStreamIfChanged()
    #expect(fixture.state.activeStripChips.isEmpty)

    goAwaiting(&fixture.state, fixture.idA)
    fixture.state.updateActiveStreamIfChanged()

    #expect(fixture.state.activeStripChips.map(\.id) == [fixture.idA])
    #expect(fixture.state.activeStripChips.first?.status == .awaiting)
  }

  @Test func dismissedThenFinishedDropsEntryEntirely() {
    var fixture = makeFixture()
    startRunning(&fixture.state, fixture.idA)
    fixture.state.updateActiveStreamIfChanged()
    fixture.state.activeStream[fixture.idA]?.dismissed = true
    fixture.state.updateActiveStreamIfChanged()

    goIdle(&fixture.state, fixture.idA)
    fixture.state.updateActiveStreamIfChanged()

    #expect(fixture.state.activeStripChips.isEmpty)
    #expect(fixture.state.activeStream[fixture.idA] == nil)
  }

  // MARK: - Exclusion / cleanup.

  @Test func removedWorktreeDropsFromStream() {
    var fixture = makeFixture()
    startRunning(&fixture.state, fixture.idA)
    fixture.state.updateActiveStreamIfChanged()
    #expect(fixture.state.activeStripChips.map(\.id) == [fixture.idA])

    fixture.state.sidebarItems.remove(id: fixture.idA)
    fixture.state.updateActiveStreamIfChanged()

    #expect(fixture.state.activeStripChips.isEmpty)
    #expect(fixture.state.activeStream[fixture.idA] == nil)
  }

  @Test func terminatingRowDropsFromStream() {
    var fixture = makeFixture()
    startRunning(&fixture.state, fixture.idA)
    fixture.state.updateActiveStreamIfChanged()

    fixture.state.sidebarItems[id: fixture.idA]?.lifecycle = .archiving
    fixture.state.updateActiveStreamIfChanged()

    #expect(fixture.state.activeStripChips.isEmpty)
    #expect(fixture.state.activeStream[fixture.idA] == nil)
  }

  // MARK: - Header activity count.

  @Test func activeCountByRepositoryReflectsUndismissedEntries() {
    var fixture = makeFixture()
    let repoID = "/tmp/repo"
    startRunning(&fixture.state, fixture.idA)
    startRunning(&fixture.state, fixture.idB)
    fixture.state.updateActiveStreamIfChanged()
    #expect(fixture.state.activeStreamCountByRepository[repoID] == 2)

    fixture.state.activeStream[fixture.idA]?.dismissed = true
    fixture.state.updateActiveStreamIfChanged()
    #expect(fixture.state.activeStreamCountByRepository[repoID] == 1)
  }

  @Test func computeSidebarStructureCarriesActiveCount() {
    var fixture = makeFixture()
    startRunning(&fixture.state, fixture.idA)
    fixture.state.updateActiveStreamIfChanged()

    let structure = fixture.state.computeSidebarStructure(groupPinned: true, groupActive: true)
    #expect(structure.activeCountByRepository["/tmp/repo"] == 1)
  }

  // MARK: - Collapse-by-default default.

  @Test func newSectionCollapsesByDefault() {
    #expect(SidebarState.Section().collapsed == true)
  }

  // MARK: - Cache invalidation wiring.

  @Test func activeStreamIsPartOfAllInvalidations() {
    #expect(CacheInvalidations.all.contains(.activeStream))
  }
}
