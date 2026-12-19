import SwiftUI

/// A picked photo: what it is, and each
/// kind of data it carries.
struct PhotoView: View {
  let photo: Photo
  let session: Session

  init(photo: Photo, session: Session) {
    self.photo = photo
    self.session = session
  }

  /// The file type, e.g. JPEG.
  private var type: String {
    photo.inspection.kind.name ?? ""
  }

  private var found: [Finding] {
    photo.inspection.findings
  }

  var body: some View {
    List {
      about
      Section("In this photo") {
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
    .navigationTitle("Photo")
    .toolbar {
      StartOverButton(session: session)
    }
  }

  private var about: some View {
    Section {
      Preview(photo.drawing)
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
          Int64(photo.bytes.count),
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
      Text("""
        The copy keeps the picture exactly \
        as it is: nothing is re-encoded or \
        resized. Your original isn't \
        changed.
        """)
    }
  }
}
