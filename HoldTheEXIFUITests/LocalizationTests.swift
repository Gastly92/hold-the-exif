import XCTest

/// Every screen's visible text is
/// translatable (see `LocalizationCheck`).
final class LocalizationTests: XCTestCase {
  override func setUp() {
    continueAfterFailure = true
  }

  @MainActor
  func testEveryScreen() {
    let check = LocalizationCheck(
      // What the photo holds (names, dates,
      // tags, sizes), shown as stored or
      // formatted by the system.
      idPrefixes: ["value."]
    )
    check.run(ScreenID.allCases)
  }
}
