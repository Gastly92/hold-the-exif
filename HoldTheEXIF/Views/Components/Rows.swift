import SwiftUI

/// One kind of data: its name and icon,
/// how much there is, and a note (why it's
/// kept, or what went wrong).
struct KindRow: View {
  let kind: Kind
  let detail: Detail?
  let note: String?
  /// Whether its icon stands out, as
  /// something sensitive.
  let flagged: Bool

  init(
    kind: Kind,
    detail: Detail? = nil,
    note: String? = nil,
    flagged: Bool = false
  ) {
    self.kind = kind
    self.detail = detail
    self.note = note
    self.flagged = flagged
  }

  /// The icon's color.
  private var tint: Color {
    flagged ? .orange : .accentColor
  }

  var body: some View {
    VStack(alignment: .leading, spacing: 4) {
      Label {
        Text(kind.title)
      } icon: {
        Image(systemName: kind.icon)
          .foregroundStyle(tint)
      }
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

/// A photo's picture, drawn small and
/// turned as it would be shown.
struct Preview: View {
  let drawing: Drawing

  init(_ drawing: Drawing) {
    self.drawing = drawing
  }

  var body: some View {
    Image(
      drawing.image,
      scale: 1,
      orientation: drawing.orientation,
      label: Text("Photo preview")
    )
    .resizable()
    .scaledToFit()
    .frame(maxHeight: 180)
    .fullWidth()
  }
}

/// Back to the start, to pick another
/// photo: at once if nothing is lost, else
/// after asking, as clean copies are
/// deleted.
struct StartOverButton: View {
  let session: Session
  @State private var asking = false

  init(session: Session) {
    self.session = session
  }

  var body: some View {
    Button("Start Over") {
      asking = session.leave()
    }
    .confirmationDialog(
      "Start over?",
      isPresented: $asking,
      titleVisibility: .visible
    ) {
      Button(
        "Delete and Start Over",
        role: .destructive
      ) {
        session.startOver()
      }
    } message: {
      Text("""
        Clean copies are deleted from Hold \
        the EXIF. Copies you saved or \
        shared stay.
        """)
    }
  }
}
