import SwiftUI

/// One photo of several: whether its copy
/// passed, and what was removed or went
/// wrong.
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
        Text("Photo \(cleaned.number)")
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
