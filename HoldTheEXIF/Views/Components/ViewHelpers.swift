import SwiftUI

extension View {
  /// Lets text grow to as many lines as it
  /// needs instead of truncating, e.g. at
  /// large text sizes.
  func wrapsText() -> some View {
    fixedSize(
      horizontal: false, vertical: true
    )
  }

  /// The accessibility identifier UI tests
  /// find this view by.
  func testID(_ id: String) -> some View {
    accessibilityIdentifier(id)
  }

  /// Takes the full width, with the content
  /// placed by `alignment`.
  func fullWidth(
    _ alignment: Alignment = .center
  ) -> some View {
    frame(
      maxWidth: .infinity,
      alignment: alignment
    )
  }

  /// Styles a button as the screen's main
  /// action, on a bar at the bottom
  /// (inside `safeAreaInset`), always in
  /// reach.
  func pinned() -> some View {
    buttonStyle(.borderedProminent)
      .tint(.indigo)
      .font(.headline)
      .controlSize(.large)
      .padding()
      .background(.bar)
  }
}
