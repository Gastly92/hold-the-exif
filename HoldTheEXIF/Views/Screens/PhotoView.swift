import SwiftUI

/// A picked photo or video: what it is,
/// and each kind of data it carries.
struct PhotoView: View {
  let photo: Photo
  let session: Session

  init(photo: Photo, session: Session) {
    self.photo = photo
    self.session = session
  }

  /// The file type, e.g. JPEG.
  private var type: String {
    video?.format
      ?? photo.inspection.kind.name ?? ""
  }

  private var found: [Finding] {
    photo.inspection.findings
  }

  /// The video, if it's one.
  private var video: VideoFile? {
    photo.inspection.video
  }

  /// The list's heading, as a key: a
  /// plain string wouldn't be translated.
  private var heading: LocalizedStringKey {
    video == nil
      ? "In this photo" : "In this video"
  }

  private var title: LocalizedStringKey {
    video == nil ? "Photo" : "Video"
  }

  var body: some View {
    List {
      about
      Section(heading) {
        if found.isEmpty {
          Text("""
            Nothing found: no location, \
            dates, camera details or other \
            metadata.
            """)
        }
        ForEach(found, id: \.kind) {
          KindRow(
            kind: $0.kind,
            detail: $0.detail
          )
        }
      }
      details
      clean
    }
    .navigationTitle(title)
    .toolbar {
      StartOverButton(session: session)
    }
  }

  private var about: some View {
    Section {
      picture
      LabeledContent("Type") {
        Text(verbatim: type)
          .testID("value.type")
      }
      if photo.isLive {
        Label(
          """
          A Live Photo: the clean copy is a \
          still photo, without the motion.
          """,
          systemImage: "livephoto"
        )
      }
      LabeledContent("Size") {
        Text(
          Int64(photo.size),
          format: .byteCount(style: .file)
        )
        .testID("value.size")
      }
      if let name = photo.name {
        LabeledContent("File name") {
          Text(verbatim: name)
            .testID("value.name")
        }
      }
    }
  }

  /// The photo's picture, or how long and
  /// big the video is.
  @ViewBuilder
  private var picture: some View {
    if let drawing = photo.drawing {
      Preview(drawing)
    } else if let video {
      LabeledContent("Length") {
        Text(verbatim: Self.length(video))
          .testID("value.length")
      }
      if let size = video.dimensions {
        LabeledContent("Dimensions") {
          Text(verbatim: """
            \(size.width) × \(size.height)
            """)
          .testID("value.dimensions")
        }
      }
    }
  }

  /// How long `video` plays, e.g. "0:05".
  private static func length(
    _ video: VideoFile
  ) -> String {
    Duration.seconds(video.duration)
      .formatted(
        .time(pattern: .minuteSecond)
      )
  }

  private var details: some View {
    Section {
      NavigationLink {
        DetailsView(photo: photo)
      } label: {
        Label(
          "Technical Details",
          systemImage: "info.circle"
        )
      }
    }
  }

  private var clean: some View {
    Section {
      Button(
        "Make Clean Copy",
        systemImage: "sparkles"
      ) {
        session.clean()
      }
      .disabled(session.isCopying)
    } footer: {
      if video == nil {
        Text("""
          The copy keeps the picture \
          exactly as it is: nothing is \
          re-encoded or resized. Your \
          original isn't \
          changed.
          """)
      } else {
        Text("""
          The copy keeps the picture and \
          sound exactly as they are: \
          nothing is re-encoded. Your \
          original isn't \
          changed.
          """)
      }
    }
  }
}
