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
/// the last screen's copies are removed,
/// saving its own in a folder apart
/// (`AppLaunch.store`).
private struct JumpHost: View {
  @State private var screen: ScreenID
  private let launch: AppLaunch
  /// The jumps so far. The body reads it,
  /// so each jump runs it again and the
  /// screen gets a new session: a jump to
  /// the screen already shown changes
  /// nothing else here, and the session
  /// left would come back as it was.
  @State private var jumps = 0

  init(launch: AppLaunch) {
    _screen = State(
      initialValue: launch.screen
    )
    self.launch = launch
  }

  var body: some View {
    ScreenHost(
      screen: screen,
      store: launch.store(jump: jumps)
    )
    .id(jumps)
    .screenJumps(
      launch.jumpable,
      screen: $screen
    ) { _ in
      AppLaunch.reset()
      jumps += 1
    }
  }
}
