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
}
