import SwiftUI

/// What the app opens: file types, size
/// limits, and the ways to bring files in.
struct FormatsView: View {
  var body: some View {
    List {
      photos
      more
    }
    .navigationTitle("Supported Files")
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
          A Live Photo's clean copy is a \
          still photo, without the motion.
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
          Choose up to \
          \(Opening.batchLimit) photos and \
          videos to clean them together.
          """,
          systemImage: "square.stack"
        )
      }
      Section("From Other Apps") {
        Label(
          """
          Share photos and videos to Hold \
          the EXIF from Photos or Files.
          """,
          systemImage: "square.and.arrow.up"
        )
      }
    }
  }
}
