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
          Up to \(Opening.batchLimit) \
          photos and videos at once.
          """,
          systemImage: "square.stack"
        )
      }
      Section("From Other Apps") {
        Label(
          """
          Share to Hold the EXIF from \
          Photos or Files.
          """,
          systemImage: "square.and.arrow.up"
        )
      }
    }
  }
}
