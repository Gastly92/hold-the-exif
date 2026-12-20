import SwiftUI

/// A photo or video being opened: shown
/// while one picked or shared from another
/// app loads and is checked. A still
/// image, not a spinner, so its snapshot
/// is the same every run.
struct OpeningView: View {
  let video: Bool
  @ScaledMetric private var iconSize: CGFloat

  init(video: Bool) {
    self.video = video
    _iconSize = ScaledMetric(
      wrappedValue: 48,
      relativeTo: .largeTitle
    )
  }

  var body: some View {
    ScrollView {
      VStack(spacing: 16) {
        Image(systemName: icon)
        .font(.system(size: iconSize))
        .foregroundStyle(.secondary)
        .accessibilityHidden(true)
        Text(title)
          .font(.title2.bold())
      }
      .multilineTextAlignment(.center)
      .wrapsText()
      .padding(24)
      .padding(.top, 40)
      .fullWidth()
    }
  }

  private var icon: String {
    video ? "video" : "photo"
  }

  private var title: LocalizedStringKey {
    video
      ? "Opening the video…"
      : "Opening the photo…"
  }
}
