import SwiftUI

/// A photo being opened: shown while a
/// photo picked in Photos, or shared from
/// another app, loads and is checked. A
/// still image, not a spinner, so its
/// snapshot is the same every run.
struct OpeningView: View {
  @ScaledMetric private var iconSize: CGFloat

  init() {
    _iconSize = ScaledMetric(
      wrappedValue: 48,
      relativeTo: .largeTitle
    )
  }

  var body: some View {
    ScrollView {
      VStack(spacing: 16) {
        Image(systemName: "photo")
          .font(.system(size: iconSize))
          .foregroundStyle(.secondary)
          .accessibilityHidden(true)
        Text("Opening the photo…")
          .font(.title2.bold())
      }
      .multilineTextAlignment(.center)
      .wrapsText()
      .padding(24)
      .padding(.top, 40)
      .fullWidth()
    }
  }
}
