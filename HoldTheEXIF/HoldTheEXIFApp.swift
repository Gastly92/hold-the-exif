import ScreenJumps
import SwiftUI
import UIKit

@main
struct HoldTheEXIFApp: App {
  private let launch: AppLaunch

  init() {
    let info = ProcessInfo.processInfo
    launch = AppLaunch(
      arguments: info.arguments
    )
    // Copies left from the last run.
    AppLaunch.reset()
    if launch.isUITesting {
      // No UIKit animations (screen pushes,
      // sheets): a tap that lands while a
      // screen is still sliding in can miss.
      UIView.setAnimationsEnabled(false)
    }
  }

  var body: some Scene {
    WindowGroup {
      JumpHost(launch: launch)
    }
  }
}

/// The app's screens from `launch`'s on.
/// For UI tests it adds hidden buttons,
/// one a screen, that show it afresh
/// without relaunching the app
/// (`screenJumps`, from the template's
/// package): each builds a new
/// `ScreenHost`, so a new session, after
/// the last screen's copies are removed.
private struct JumpHost: View {
  @State private var screen: ScreenID
  private let jumpable: Bool

  init(launch: AppLaunch) {
    _screen = State(
      initialValue: launch.screen
    )
    jumpable = launch.jumpable
  }

  var body: some View {
    ScreenHost(screen: screen)
      .screenJumps(
        jumpable,
        screen: $screen
      ) { _ in
        AppLaunch.reset()
      }
  }
}
