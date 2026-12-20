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
        matching: .images,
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
        \(Opening.limitText). Choose up to \
        \(Opening.batchLimit) to clean them \
        together. You can also share \
        photos to Hold the EXIF from Photos \
        or Files. A Live Photo's copy is a \
        still photo. Videos aren't \
        supported yet.
        """)
    }
  }
}
