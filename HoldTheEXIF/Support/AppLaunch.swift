import Foundation
import ScreenJumps

/// What the app does at launch: read the
/// launch arguments. Kept out of the `App`
/// so it can be unit tested.
struct AppLaunch {
  let isUITesting: Bool
  /// The screen to start on: the start
  /// screen, or in UI tests the one given
  /// with `-showScreen <id>`.
  let screen: ScreenID
  /// In UI tests, with `-screenJumps`:
  /// hidden buttons show any screen
  /// without relaunching (`JumpHost`).
  let jumpable: Bool

  init(arguments args: [String]) {
    let testing = args.contains("-uiTesting")
    isUITesting = testing
    let id = args
      .drop { $0 != "-showScreen" }
      .dropFirst()
      .first
    let shown = testing
      ? id.flatMap(ScreenID.init(rawValue:))
      : nil
    screen = shown ?? .start
    jumpable = testing
      && args.contains("-screenJumps")
  }

  /// Removes the copies left from the
  /// last run, or in UI tests from the
  /// last screen, so a jump shows a
  /// screen as a fresh launch would.
  static func reset() {
    Exports().clear()
    Videos.clear()
  }
}

/// UI tests jump between the screens
/// within one launch (`JumpHost`'s
/// `screenJumps`). Here, not with
/// `ScreenID`, as the Share extension
/// compiles that file without the
/// template's package.
extension ScreenID: Jumpable {}
