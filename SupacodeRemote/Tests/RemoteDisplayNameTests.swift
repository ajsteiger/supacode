import XCTest

@testable import SupacodeRemote

final class RemoteDisplayNameTests: XCTestCase {
  func testDecodesPercentEncodingForFullPath() {
    XCTAssertEqual(RemoteDisplayName.full("/Users/me/My%20Repo"), "/Users/me/My Repo")
  }

  func testLeafIsLastDecodedComponent() {
    // The Mac encodes spaces (%20) but leaves real path separators as "/", so
    // the leaf is the decoded last path component.
    XCTAssertEqual(RemoteDisplayName.leaf("/Users/me/My%20Repo"), "My Repo")
    XCTAssertEqual(RemoteDisplayName.leaf("/Users/me/proj/some%20worktree"), "some worktree")
  }

  func testLeafHandlesTrailingSlash() {
    XCTAssertEqual(RemoteDisplayName.leaf("/Users/me/worktree/"), "worktree")
  }

  func testWorktreeAndRepoExposeFriendlyNames() {
    let worktree = Worktree(id: "/Users/me/My%20Worktree", focused: true)
    XCTAssertEqual(worktree.displayName, "My Worktree")
    XCTAssertEqual(worktree.fullPath, "/Users/me/My Worktree")

    let repo = Repo(id: "/Users/me/Some%20Repo")
    XCTAssertEqual(repo.displayName, "Some Repo")
    XCTAssertEqual(repo.fullPath, "/Users/me/Some Repo")
  }
}
