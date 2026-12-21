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

  /// What can show who or where.
  private var sensitive: [Finding] {
    found.filter(\.kind.isSensitive)
  }

  /// Everything else found.
  private var others: [Finding] {
    found.filter { !$0.kind.isSensitive }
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

  /// The rest's heading, after what's
  /// sensitive.
  private var also: LocalizedStringKey {
    video == nil
      ? "Also in this photo"
      : "Also in this video"
  }

  private var title: LocalizedStringKey {
    video == nil ? "Photo" : "Video"
  }

  var body: some View {
    List {
      summary
      about
      if !sensitive.isEmpty {
        Section(
          "Can show who or where you are"
        ) {
          rows(sensitive)
        }
      }
      if !others.isEmpty || found.isEmpty {
        Section(
          sensitive.isEmpty ? heading : also
        ) {
          if found.isEmpty {
            Text("""
              Nothing found: no location, \
              dates, camera details or \
              other metadata.
              """)
          }
          rows(others)
        }
      }
      details
    }
    .navigationTitle(title)
    .toolbar {
      StartOverButton(session: session)
    }
    .safeAreaInset(edge: .bottom) {
      clean
    }
  }

  /// What a clean copy removes, in one
  /// line, if anything.
  @ViewBuilder
  private var summary: some View {
    if let text = photo.inspection.summary {
      Section {
        Label {
          Text(verbatim: text)
        } icon: {
          Image(systemName: "eye")
        }
        .font(.headline)
      }
    }
  }

  /// A row for each of `findings`.
  private func rows(
    _ findings: [Finding]
  ) -> some View {
    ForEach(findings, id: \.kind) {
      KindRow(
        kind: $0.kind,
        detail: $0.detail,
        flagged: $0.kind.isSensitive
      )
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

  /// The main action, always in reach at
  /// the bottom of the screen.
  private var clean: some View {
    Button {
      session.clean()
    } label: {
      Label(
        "Make Clean Copy",
        systemImage: "sparkles"
      )
      .fullWidth()
    }
    .buttonStyle(.borderedProminent)
    .controlSize(.large)
    .disabled(session.isCopying)
    .padding()
    .background(.bar)
  }
}
