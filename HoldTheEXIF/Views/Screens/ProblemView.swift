import SwiftUI

/// Why a photo couldn't be opened or a copy
/// made; a copy can be tried again. A
/// scrolling page rather than
/// `ContentUnavailableView`, which can't
/// grow or scroll, so its text would be
/// clipped at large text sizes.
struct ProblemView: View {
  static let icon =
    "exclamationmark.triangle"

  let problem: Problem
  let session: Session
  /// Whether Try Again is offered: the
  /// photo is kept, only its copy failed.
  let retry: Bool

  @ScaledMetric(relativeTo: .largeTitle)
  private var iconSize: CGFloat = 48

  init(
    problem: Problem,
    session: Session,
    retry: Bool
  ) {
    self.problem = problem
    self.session = session
    self.retry = retry
  }

  var body: some View {
    ScrollView {
      message
        .multilineTextAlignment(.center)
        .wrapsText()
        .padding(24)
        .padding(.top, 40)
        .fullWidth()
    }
    .safeAreaInset(edge: .bottom) {
      VStack(spacing: 12) {
        actions
      }
      .pinned()
    }
  }

  /// Try Again first, if offered; then
  /// Choose Another File is the lesser
  /// button.
  @ViewBuilder
  private var actions: some View {
    if retry {
      Button {
        session.retry()
      } label: {
        Text("Try Again")
          .fullWidth()
      }
      another
        .buttonStyle(.bordered)
    } else {
      another
    }
  }

  private var another: some View {
    Button {
      session.startOver()
    } label: {
      Text("Choose Another File")
        .fullWidth()
    }
  }

  private var message: some View {
    VStack(spacing: 16) {
      Image(systemName: Self.icon)
        .font(.system(size: iconSize))
        .foregroundStyle(.secondary)
        .accessibilityHidden(true)
      Text(problem.title)
        .font(.title2.bold())
        .accessibilityAddTraits(.isHeader)
      Text(problem.message)
    }
  }
}
