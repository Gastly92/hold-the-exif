import PhotosUI
import SwiftUI
import UniformTypeIdentifiers

/// Where the app starts: pick a photo in
/// Photos or Files.
struct StartView: View {
  @Bindable private var session: Session

  init(session: Session) {
    self.session = session
  }

  var body: some View {
    List {
      Section {
        Text("""
          See what a photo carries, then \
          share a copy without its hidden \
          data. Your original is never \
          changed.
          """)
      }
      choose
      Section {
        NavigationLink {
          FormatsView()
        } label: {
          Label(
            "Supported Files",
            systemImage: "doc.on.doc"
          )
        }
      }
      Section {
        Label(
          """
          Everything happens on your \
          iPhone. Nothing is uploaded.
          """,
          systemImage: "lock"
        )
      }
    }
    .navigationTitle("Hold the EXIF")
    .fileImporter(
      isPresented: $session.isChoosingFile,
      allowedContentTypes: [
        .jpeg, .heic, .png, .webP,
        .quickTimeMovie, .mpeg4Movie,
      ],
      allowsMultipleSelection: true,
      onCompletion: session.importFile
    )
  }

  /// The most photos picked at once.
  private var limit: Int {
    Opening.batchLimit
  }

  private var choose: some View {
    Section {
      PhotosPicker(
        selection: $session.photoItems,
        maxSelectionCount: limit,
        selectionBehavior: .ordered,
        matching: .any(
          of: [.images, .videos]
        ),
        preferredItemEncoding: .current
      ) {
        Label(
          "Choose from Photos",
          systemImage: "photo.on.rectangle"
        )
      }
      Button(
        "Choose from Files",
        systemImage: "folder"
      ) {
        session.isChoosingFile = true
      }
    } footer: {
      Text("""
        Choose up to \(limit) photos and \
        videos at once.
        """)
    }
  }
}
