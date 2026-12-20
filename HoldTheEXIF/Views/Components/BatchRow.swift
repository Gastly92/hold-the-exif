import SwiftUI

/// One photo or video of several: whether
/// its copy passed, and what was removed
/// or went wrong.
struct BatchRow: View {
  private static let passed =
    "checkmark.seal.fill"
  let cleaned: Cleaned

  init(cleaned: Cleaned) {
    self.cleaned = cleaned
  }

  var body: some View {
    VStack(alignment: .leading, spacing: 4) {
      Label {
        Text(name)
      } icon: {
        icon
      }
      Group {
        note
        if cleaned.isLive {
          Text("""
            A still photo: the motion isn't \
            included.
            """)
        }
      }
      .font(.subheadline)
      .foregroundStyle(.secondary)
      .wrapsText()
    }
  }

  /// "Photo 2" or "Video 2".
  private var name: LocalizedStringKey {
    let number = cleaned.number
    return cleaned.isVideo
      ? "Video \(number)"
      : "Photo \(number)"
  }

  @ViewBuilder
  private var icon: some View {
    if cleaned.passed {
      Image(systemName: Self.passed)
        .foregroundStyle(.green)
        .accessibilityLabel("Passed")
    } else {
      Image(systemName: ProblemView.icon)
        .foregroundStyle(.orange)
        .accessibilityLabel("Not offered")
    }
  }

  @ViewBuilder
  private var note: some View {
    if let problem = cleaned.problem {
      Text(problem.title)
    } else if cleaned.passed {
      Text(cleaned.summary)
    } else {
      Text("""
        Didn't pass the check, so it isn't \
        offered.
        """)
    }
  }
}
