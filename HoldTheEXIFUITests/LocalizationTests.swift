import ScreenTests
import XCTest

/// Every screen's visible text is
/// translatable (the template's shared
/// `LocalizationCheck`).
final class LocalizationTests: XCTestCase {
  /// Launches on `screen` with `arguments`.
  @MainActor
  private func launch(
    _ screen: ScreenID,
    _ arguments: [String]
  ) -> App {
    App.start(
      screen: screen,
      arguments: arguments
    )
  }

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
    // One launch, jumping between the
    // screens; a failed jump fails its
    // screen.
    check.run(
      ScreenID.allCases, launch: launch
    )
  }
}
