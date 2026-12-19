import SwiftUI
import UIKit

/// One kind of data: its name and icon,
/// how much there is, and a note (why it's
/// kept, or what went wrong).
struct KindRow: View {
  let kind: Kind
  let detail: Detail?
  let note: String?

  init(
    kind: Kind,
    detail: Detail? = nil,
    note: String? = nil
  ) {
    self.kind = kind
    self.detail = detail
    self.note = note
  }

  var body: some View {
    VStack(alignment: .leading, spacing: 4) {
      Label(
        kind.title,
        systemImage: kind.icon
      )
      Group {
        if let detail {
          shown(detail)
            .testID("value.\(kind)")
        }
        if let note {
          Text(note)
        }
      }
      .font(.subheadline)
      .foregroundStyle(.secondary)
      .wrapsText()
    }
  }

  @ViewBuilder
  private func shown(
    _ detail: Detail
  ) -> some View {
    switch detail {
    case .text(let text):
      Text(verbatim: text)
    case .place(let place):
      Text(verbatim: Self.degrees(place))
    case .count(let count):
      if kind.countsFields {
        Text("\(count) fields")
      }
    case .bytes(let size):
      Text(
        Int64(size),
        format: .byteCount(style: .file)
      )
    case .turned(let turn):
      Text(Detail.turn(turn))
    }
  }

  /// "48.8567, 2.3508".
  private static func degrees(
    _ place: Coordinate
  ) -> String {
    let style = FloatingPointFormatStyle<
      Double
    >
    .number
    .precision(.fractionLength(4))
    return [place.latitude, place.longitude]
      .map { $0.formatted(style) }
      .joined(separator: ", ")
  }
}

/// A photo's picture, turned as it would
/// be shown, or nothing if it can't be
/// drawn.
struct Preview: View {
  let bytes: [UInt8]

  init(bytes: [UInt8]) {
    self.bytes = bytes
  }

  var body: some View {
    let image = UIImage(data: Data(bytes))
    if let image {
      Image(uiImage: image)
        .resizable()
        .scaledToFit()
        .frame(maxHeight: 180)
        .fullWidth()
        .accessibilityLabel("Photo preview")
    }
  }
}

/// Back to the start, to pick another
/// photo.
struct StartOverButton: View {
  let session: Session

  init(session: Session) {
    self.session = session
  }

  var body: some View {
    Button(
      "Choose Another",
      systemImage: "arrow.uturn.backward"
    ) {
      session.startOver()
    }
  }
}
