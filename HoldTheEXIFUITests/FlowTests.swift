import XCTest

/// The taps that move between screens.
final class FlowTests: XCTestCase {
  /// A photo's clean copy is made, saved,
  /// checked and offered to share.
  @MainActor
  func testMakesACleanCopy() {
    let app = App.start(screen: .photo)
    let make = app.button("Make Clean Copy")
    XCTAssertTrue(make.appears())
    make.tap()
    XCTAssertTrue(
      app.bar("Clean Copy").appears()
    )
    let verdict =
      "Checked: nothing private left"
    XCTAssertTrue(
      app.text(verdict).appears()
    )
    XCTAssertTrue(
      app.button("Share or Save Copy").exists
    )
  }

  @MainActor
  func testOpensTechnicalDetails() {
    let app = App.start(screen: .photo)
    app.button("Technical Details").tap()
    XCTAssertTrue(
      app.bar("Technical Details").appears()
    )
  }

  @MainActor
  func testStartsOver() {
    let app = App.start(screen: .copy)
    app.button("Choose Another").tap()
    XCTAssertTrue(
      app.bar("Hold the EXIF").appears()
    )
  }

  /// Files opens its picker (the system's
  /// own, out of the app).
  @MainActor
  func testOpensFiles() {
    let app = App.start(screen: .start)
    app.button("Choose from Files").tap()
    let cancel = app.button("Cancel")
    XCTAssertTrue(cancel.appears(within: 10))
  }
}
