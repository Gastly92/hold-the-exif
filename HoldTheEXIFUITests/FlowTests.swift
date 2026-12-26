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
    let make = app.button("Make a Copy")
    XCTAssertTrue(make.appears())
    make.tap()
    XCTAssertTrue(
      app.bar("Clean Copy").appears()
    )
    let verdict = "Clean copy verified"
    XCTAssertTrue(
      app.text(verdict).appears()
    )
    XCTAssertTrue(
      app.button("Share or Save").exists
    )
  }

  /// A photo of several opens its own
  /// copy's check.
  @MainActor
  func testOpensACopyFromABatch() {
    let app = App.show(.batch)
    XCTAssertTrue(
      app.button("Share 2 Copies").appears()
    )
    app.button("batch.1").tap()
    XCTAssertTrue(
      app.bar("Clean Copy").appears()
    )
  }

  @MainActor
  func testRecoversFromDamage() {
    let app = App.show(.damaged)
    app.button("Choose Another File").tap()
    XCTAssertTrue(
      app.bar("Hold the EXIF").appears()
    )
  }

  /// A copy that couldn't be saved is
  /// made again from the photo kept.
  @MainActor
  func testTriesACopyAgain() {
    let app = App.show(.notSaved)
    app.button("Try Again").tap()
    XCTAssertTrue(
      app.bar("Clean Copy").appears()
    )
  }

  @MainActor
  func testCancelsOneCopy() {
    let app = App.show(.checking)
    app.button("Cancel").tap()
    XCTAssertTrue(
      app.bar("Hold the EXIF").appears()
    )
  }

  @MainActor
  func testNoVerifiedCopies() {
    let app = App.show(.batchFailed)
    let none = app.text(
      "No copies passed verification"
    )
    XCTAssertTrue(none.appears())
    XCTAssertFalse(
      app.button("Share 0 Copies").exists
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
