import ScreenTests
import XCTest

/// A jump opens a screen afresh, within
/// the same launch, whatever was done on
/// the one before (`JumpHost`,
/// `AppLaunch.reset`). Strict: a jump
/// that failed, with the app launched
/// again instead, fails here (`App.jump`).
final class JumpTests: XCTestCase {
  /// Started over on the copy's screen
  /// (its copy deleted), a jump to the
  /// same screen shows the copy again,
  /// and counts as one more jump.
  @MainActor
  func testJumpStartsAfresh() {
    let app = App.show(.copy)
    app.button("Start Over").tap()
    app.button("Delete and Start Over").tap()
    XCTAssertTrue(
      app.bar("Hold the EXIF").appears()
    )
    let again = App.jump(to: .copy, in: app)
    XCTAssertTrue(
      again.bar("Clean Copy").appears()
    )
  }

  /// A launch isn't taken for a jump:
  /// with the app forgotten, `show`
  /// launches it again, as it does when
  /// a jump fails, and `App.jump` fails.
  @MainActor
  func testLaunchIsNoJump() {
    let app = App.show(.start)
    ScreenJumping.forget()
    XCTExpectFailure("A launch, no jump") {
      let shown = App.jump(
        to: .formats, in: app
      )
      XCTAssertEqual(shown.jumps, 0)
    }
  }
}
