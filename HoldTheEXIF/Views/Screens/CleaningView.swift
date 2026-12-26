import SwiftUI

/// One copy in two steps, or a batch
/// counted by item. Cancel returns to
/// the picker screen.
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

  private var single: some View {
    VStack(spacing: 16) {
      if done == 0 {
        Text("Making a copy…")
      } else {
        Text("Checking the copy…")
      }
      ProgressView(
        value: Double(done), total: 2
      )
    }
    .font(.title2.bold())
  }

  var body: some View {
    ScrollView {
      VStack(spacing: 16) {
        Image(systemName: "photo.stack")
          .font(.system(size: iconSize))
          .foregroundStyle(.secondary)
          .accessibilityHidden(true)
        if count == 1 {
          single
        } else {
          Text("""
            Cleaning \(done + 1) of \
            \(count)…
            """)
            .font(.title2.bold())
          ProgressView(
            value: Double(done),
            total: Double(count)
          )
        }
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
