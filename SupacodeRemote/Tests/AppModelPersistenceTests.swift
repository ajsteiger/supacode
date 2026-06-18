import XCTest

@testable import SupacodeRemote

/// Verifies that connection details (host / port / username / auth / password)
/// are stored on edit and restored by a fresh ``AppModel``, i.e. they survive
/// app restarts during fast iteration.
@MainActor
final class AppModelPersistenceTests: XCTestCase {
  private let configKey = "supacode.remote.config"

  override func tearDown() {
    UserDefaults.standard.removeObject(forKey: configKey)
    super.tearDown()
  }

  func testEditsPersistAcrossRelaunch() {
    let model = AppModel()
    model.config.host = "100.64.0.7"
    model.config.username = "alex"
    model.config.port = 2222
    model.config.authKind = .password
    model.secretInput = "s3cr3t-pw"
    // Mirrors the view's `.onChange` → `persist()` on every edit.
    model.persist()
    defer { KeychainStore.delete(account: model.config.keychainAccount) }

    // A brand-new instance models the next cold launch.
    let reloaded = AppModel()
    XCTAssertEqual(reloaded.config.host, "100.64.0.7")
    XCTAssertEqual(reloaded.config.username, "alex")
    XCTAssertEqual(reloaded.config.port, 2222)
    XCTAssertEqual(reloaded.config.authKind, .password)
    XCTAssertEqual(reloaded.secretInput, "s3cr3t-pw")
  }
}
