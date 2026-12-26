@testable import HoldTheEXIF
import SwiftUI

/// Screens for snapshot and App Store tests:
/// each as `ScreenHost` shows it, set up as
/// in UI tests.
@MainActor
enum TestScreens {
  /// `screen`, with its sample photo.
  static func page(
    _ screen: ScreenID
  ) -> some View {
    ScreenHost(screen: screen)
      .transaction { $0.animation = nil }
  }

  /// The screen `stage` shows, in a session
  /// saving its copies in `store`.
  static func page(
    _ stage: Stage,
    store: any CopyStore
  ) -> some View {
    ScreenHost(
      session: Session(
        stage: stage, store: store
      ),
      done: nil
    )
    .transaction { $0.animation = nil }
  }
}
