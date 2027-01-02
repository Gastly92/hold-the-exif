import SwiftUI

/// What the app opens: file types, size
/// limits, the ways to bring files in,
/// and where to read more.
struct FormatsView: View {
  /// Whether to link to the app's web
  /// pages: not in the Share extension,
  /// which can't open them.
  private let links: Bool

  init(links: Bool) {
    self.links = links
  }

  var body: some View {
    List {
      photos
      more
      if links {
        about
      }
    }
    .navigationTitle("Supported Files")
    .navigationBarTitleDisplayMode(.inline)
  }

  private var photos: some View {
    Group {
      Section("Photos") {
        Label(
          """
          JPEG, HEIC, PNG and WebP, up to \
          \(Opening.limitText) and \
          \(Opening.megapixels) megapixels.
          """,
          systemImage: "photo"
        )
        Label(
          """
          A Live Photo's copy is a still \
          photo.
          """,
          systemImage: "livephoto"
        )
      }
      Section("Videos") {
        Label(
          """
          MOV and MP4, up to \
          \(Opening.videoLimitText).
          """,
          systemImage: "video"
        )
      }
    }
  }

  /// Several at once, and from other apps.
  private var more: some View {
    Group {
      Section("Several at Once") {
        Label(
          """
          Any number of photos and \
          videos, while this iPhone has \
          room for the copies.
          """,
          systemImage: "square.stack"
        )
      }
      Section("Without Opening the App") {
        Label(
          """
          In Photos or Files, tap Share, \
          then Hold the EXIF, to clean a \
          photo or video right there.
          """,
          systemImage: "square.and.arrow.up"
        )
      }
    }
  }

  /// The privacy policy and support page.
  private var about: some View {
    Section("About") {
      link(
        "Privacy Policy",
        icon: "hand.raised",
        to: Pages.privacy
      )
      link(
        "Help and Support",
        icon: "questionmark.circle",
        to: Pages.support
      )
    }
  }

  /// A row that opens `address` in Safari.
  private func link(
    _ title: LocalizedStringKey,
    icon: String,
    to address: String
  ) -> some View {
    URL(string: address).map {
      Link(destination: $0) {
        Label(title, systemImage: icon)
      }
    }
  }
}
