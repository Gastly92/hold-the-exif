import SwiftUI

/// How a check came out, in one line at
/// the top of a list: a green seal on a
/// green row if it passed, else an orange
/// warning on an orange row.
struct Verdict: View {
  private let title: LocalizedStringKey
  private let passed: Bool

  init(
    _ title: LocalizedStringKey,
    passed: Bool
  ) {
    self.title = title
    self.passed = passed
  }

  private var color: Color {
    passed ? .green : .orange
  }

  private var icon: String {
    passed
      ? "checkmark.seal.fill"
      : ProblemView.icon
  }

  var body: some View {
    Label {
      Text(title)
    } icon: {
      Image(systemName: icon)
        .foregroundStyle(color)
        .accessibilityHidden(true)
    }
    .font(.headline)
    .listRowBackground(color.opacity(0.12))
  }
}
