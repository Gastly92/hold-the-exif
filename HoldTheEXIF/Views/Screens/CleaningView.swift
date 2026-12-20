import SwiftUI

/// Several photos being cleaned, one at a
/// time: how many are done, and Cancel to
/// stop and go back to the start. A still
/// image, not a spinner, so its snapshot
/// is the same every run.
struct CleaningView: View {
  let done: Int
  let count: Int
  let session: Session
  @ScaledMetric private var iconSize: CGFloat

  init(
    done: Int,
    of count: Int,
    session: Session
  ) {
    self.done = done
    self.count = count
    self.session = session
    _iconSize = ScaledMetric(
      wrappedValue: 48,
      relativeTo: .largeTitle
    )
  }

  var body: some View {
    ScrollView {
      VStack(spacing: 16) {
        Image(systemName: "photo.stack")
          .font(.system(size: iconSize))
          .foregroundStyle(.secondary)
          .accessibilityHidden(true)
        Text("""
          Cleaning photo \(done + 1) of \
          \(count)…
          """)
          .font(.title2.bold())
        ProgressView(
          value: Double(done),
          total: Double(count)
        )
        Button("Cancel", role: .cancel) {
          session.startOver()
        }
        .buttonStyle(.bordered)
      }
      .multilineTextAlignment(.center)
      .wrapsText()
      .padding(24)
      .padding(.top, 40)
      .fullWidth()
    }
  }
}
