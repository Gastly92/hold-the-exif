@testable import HoldTheEXIF
import XCTest

final class AppLaunchTests: XCTestCase {
  func testNormalLaunch() {
    let normal = AppLaunch(arguments: [
      "-showScreen", "copy",
    ])
    XCTAssertFalse(normal.isUITesting)
    XCTAssertEqual(normal.screen, .start)
  }

  func testUITestsPickAScreen() {
    let shown = AppLaunch(arguments: [
      "-uiTesting", "-showScreen", "copy",
    ])
    XCTAssertTrue(shown.isUITesting)
    XCTAssertEqual(shown.screen, .copy)
    let unknown = AppLaunch(arguments: [
      "-uiTesting", "-showScreen", "nope",
    ])
    XCTAssertEqual(unknown.screen, .start)
  }

  /// The hidden screen buttons only in UI
  /// tests that ask for them.
  func testJumps() {
    let plain = AppLaunch(arguments: [
      "-uiTesting",
    ])
    XCTAssertFalse(plain.jumpable)
    let jumping = AppLaunch(arguments: [
      "-uiTesting", "-screenJumps",
    ])
    XCTAssertTrue(jumping.jumpable)
    let normal = AppLaunch(arguments: [
      "-screenJumps",
    ])
    XCTAssertFalse(normal.jumpable)
  }

  /// A jump, like a launch, removes the
  /// copies the last screen left.
  func testResetClearsCopies() throws {
    let store = Exports()
    let saved = try store.save(
      [1], number: nil
    )
    let files = FileManager.default
    XCTAssertTrue(
      files.fileExists(atPath: saved.path())
    )
    AppLaunch.reset()
    XCTAssertFalse(
      files.fileExists(atPath: saved.path())
    )
  }

  /// Without the jump buttons every
  /// screen saves in the app's one folder,
  /// as it always did.
  func testStoreIsSharedWithoutJumps() {
    let launch = AppLaunch(arguments: [
      "-uiTesting",
    ])
    XCTAssertEqual(
      launch.store(jump: 3).folder,
      Exports().folder
    )
  }

  /// The screen a jump left clears its
  /// copies late, after the next screen
  /// has made its own: that one stays
  /// readable, as each saves apart. The
  /// next reset removes both.
  func testLateClearSparesNextCopy()
  async throws {
    let launch = AppLaunch(arguments: [
      "-uiTesting", "-screenJumps",
    ])
    let old = launch.store(jump: 0)
    let left = try old.save(
      [1], number: nil
    )
    let late = Exporter(store: old)
    AppLaunch.reset()
    let next = try launch.store(jump: 1)
      .save([2], number: nil)
    await late.clear(generation: 0)
    XCTAssertEqual(
      try Data(contentsOf: next),
      Data([2])
    )
    let files = FileManager.default
    XCTAssertFalse(
      files.fileExists(atPath: left.path())
    )
    AppLaunch.reset()
    XCTAssertFalse(
      files.fileExists(atPath: next.path())
    )
  }
}
