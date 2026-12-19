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
      allowedContentTypes: [.jpeg, .heic],
      onCompletion: session.importFile
    )
  }

  private var choose: some View {
    Section {
      PhotosPicker(
        selection: $session.photoItem,
        matching: .all(of: [
          .images, .not(.livePhotos),
        ]),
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
        JPEG and HEIC photos up to \
        \(Opening.limitText). You can also \
        share a photo to Hold the EXIF from \
        Photos or Files. Live Photos and \
        videos aren't supported yet.
        """)
    }
  }
}
