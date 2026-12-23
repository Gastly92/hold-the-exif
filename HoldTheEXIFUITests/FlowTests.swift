import XCTest

/// The taps that move between screens.
final class FlowTests: XCTestCase {
  /// A photo's clean copy is made, saved,
  /// checked and offered to share. (On
  /// `plainPhoto` the buttons fit on
  /// screen; List leaves out rows below.)
  @MainActor
  func testMakesACleanCopy() {
    let app = App.show(.plainPhoto)
    let make = app.button("Make Clean Copy")
    XCTAssertTrue(make.appears())
    make.tap()
    XCTAssertTrue(
      app.bar("Clean Copy").appears()
    )
    let verdict = "Checked: metadata removed"
    XCTAssertTrue(
      app.text(verdict).appears()
    )
    XCTAssertTrue(
      app.button("Share").exists
    )
  }

  /// A photo of several opens its own
  /// copy's check.
  @MainActor
  func testOpensACopyFromABatch() {
    let app = App.show(.batch)
    XCTAssertTrue(
      app.button("Share").appears()
    )
    app.button("batch.1").tap()
    XCTAssertTrue(
      app.bar("Clean Copy").appears()
    )
  }

  /// Cancel stops a batch and goes back to
  /// the start.
  @MainActor
  func testCancelsABatch() {
    let app = App.show(.cleaning)
    app.button("Cancel").tap()
    XCTAssertTrue(
      app.bar("Hold the EXIF").appears()
    )
  }

  @MainActor
  func testOpensTechnicalDetails() {
    let app = App.show(.plainPhoto)
    app.button("Technical Details").tap()
    XCTAssertTrue(
      app.bar("Technical Details").appears()
    )
  }

  /// The start screen opens the list of
  /// what the app works with.
  @MainActor
  func testOpensSupportedFiles() {
    let app = App.show(.start)
    app.button("Supported Files").tap()
    XCTAssertTrue(
      app.bar("Supported Files").appears()
    )
  }

  /// Start Over asks first when a clean
  /// copy would be deleted.
  @MainActor
  func testStartsOver() {
    let app = App.show(.copy)
    app.button("Start Over").tap()
    let sure = app.button(
      "Delete and Start Over"
    )
    XCTAssertTrue(sure.appears())
    sure.tap()
    XCTAssertTrue(
      app.bar("Hold the EXIF").appears()
    )
  }

  /// In the Share extension, Done closes
  /// the sheet; on the `shared` screen it
  /// goes back to the start instead.
  @MainActor
  func testSharedPhotoHasDone() {
    let app = App.show(.shared)
    app.button("Done").tap()
    XCTAssertTrue(
      app.bar("Hold the EXIF").appears()
    )
  }

  /// Files opens its picker. The picker
  /// is drawn by another process, which
  /// the test can't see into, so it checks
  /// that the picker covers the button.
  /// A launch of its own: the picker
  /// stays open, over the jump buttons.
  @MainActor
  func testOpensFiles() {
    let app = App.start(screen: .start)
    let files = app.button(
      "Choose from Files"
    )
    files.tap()
    let covered = XCTNSPredicateExpectation(
      predicate: NSPredicate(
        format: "hittable == false"
      ),
      object: files
    )
    let result = XCTWaiter().wait(
      for: [covered], timeout: 10
    )
    XCTAssertEqual(result, .completed)
  }
}
