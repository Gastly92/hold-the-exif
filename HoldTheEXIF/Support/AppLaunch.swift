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

  /// Where the screen shown after `jump`
  /// jumps saves its copies: the app's
  /// one folder, or with the hidden jump
  /// buttons a folder of its own inside
  /// it. A session clears its copies off
  /// the main actor (`Exporter`), so one
  /// left by a jump could still be at it
  /// once the next screen has made its
  /// copy, and in one shared folder would
  /// delete that too.
  func store(jump: Int) -> Exports {
    let all = Exports()
    guard jumpable else {
      return all
    }
    return Exports(
      folder: all.folder.appending(
        path: "jump-\(jump)"
      )
    )
  }

  /// Removes the copies left from the
  /// last run, or in UI tests from every
  /// screen before (`store`), so a jump
  /// shows a screen as a fresh launch
  /// would.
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
