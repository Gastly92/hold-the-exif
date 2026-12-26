import SwiftUI

/// A photo's parts (JPEG segments, HEIF
/// items) and EXIF fields, as stored, for
/// people who want the detail.
struct DetailsView: View {
  let photo: Photo

  init(photo: Photo) {
    self.photo = photo
  }

  private var parts: [Inspection.Part] {
    photo.inspection.parts
  }

  private var entries: [Exif.Entry] {
    photo.inspection.exif?.entries ?? []
  }

  var body: some View {
    List {
      if !entries.isEmpty {
        Section("EXIF Fields") {
          ForEach(
            entries.indices,
            id: \.self
          ) {
            field(entries[$0])
          }
        }
      }
      Section {
        ForEach(parts.indices, id: \.self) {
          segment(parts[$0])
        }
      } header: {
        switch photo.inspection.kind {
        case .heic:
          Text("Items")
        case .png, .webp:
          Text("Chunks")
        case .video:
          Text("Boxes")
        default:
          Text("Segments")
        }
      }
      trailer
    }
    .navigationTitle("Technical Details")
    .navigationBarTitleDisplayMode(.inline)
  }

  private func segment(
    _ part: Inspection.Part
  ) -> some View {
    LabeledContent {
      bytes(part.size)
    } label: {
      Text(verbatim: part.name)
        .testID("value.marker")
      Text(part.role.title)
    }
  }

  private func field(
    _ entry: Exif.Entry
  ) -> some View {
    LabeledContent {
      if let text = entry.field.shown {
        Text(verbatim: text)
          .testID("value.field")
      } else {
        bytes(entry.field.size)
      }
    } label: {
      Text(verbatim: Exif.name(of: entry))
        .testID("value.tag")
    }
  }

  @ViewBuilder
  private var trailer: some View {
    let size = photo.inspection.trailer
    if size > 0 {
      Section {
        LabeledContent(
          "After End of Image"
        ) {
          bytes(size)
        }
      }
    }
  }

  private func bytes(
    _ size: Int
  ) -> some View {
    Text(
      Int64(size),
      format: .byteCount(style: .file)
    )
    .testID("value.size")
  }
}
