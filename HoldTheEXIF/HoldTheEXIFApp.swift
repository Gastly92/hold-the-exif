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
    Exports().clear()
    Videos.clear()
    if launch.isUITesting {
      // No UIKit animations (screen pushes,
      // sheets): a tap that lands while a
      // screen is still sliding in can miss.
      UIView.setAnimationsEnabled(false)
    }
  }

  var body: some Scene {
    WindowGroup {
      ScreenHost(screen: launch.screen)
    }
  }
}
