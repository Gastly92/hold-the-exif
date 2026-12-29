import XCTest

/// A jump opens a screen afresh, within
/// the same launch, whatever was done on
/// the one before (`JumpHost`,
/// `AppLaunch.reset`). Strict: a jump
/// that fails, fails here (`app.jump`),
/// with no launch in its place.
final class JumpTests: XCTestCase {
  /// Started over on the copy's screen
  /// (its copy deleted), a jump to the
  /// same screen shows the copy again.
  @MainActor
  func testJumpStartsAfresh() {
    let app = App.show(.copy)
    app.button("Start Over").tap()
    app.button("Delete and Start Over").tap()
    XCTAssertTrue(
      app.bar("Hold the EXIF").appears()
    )
    app.jump(to: .copy)
    XCTAssertTrue(
      app.bar("Clean Copy").appears()
    )
  }
}
