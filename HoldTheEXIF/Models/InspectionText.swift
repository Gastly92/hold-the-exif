import Foundation

/// Text a photo's data is shown with.
extension Inspection {
  /// What text outside EXIF says of `kind`
  /// (`Reading.notes`), as EXIF fields
  /// would be shown, or nil if none.
  static func noted(
    _ kind: Kind,
    _ read: Reading
  ) -> Detail? {
    let all = read.notes[kind, default: []]
    guard !all.isEmpty else {
      return nil
    }
    let words = all.compactMap {
      $0?.trimmingCharacters(
        in: .whitespaces
      )
    }
    .filter { !$0.isEmpty }
    let shown = unique(words).map {
      kind == .date ? When.shown($0) : $0
    }
    return shown.isEmpty || kind == .identity
      ? .count(all.count)
      : .text(shown.joined(separator: " "))
  }

  /// The text of `kind`'s fields, joined
  /// (e.g. make and model), or how many
  /// there are if none is text.
  static func named(
    _ kind: Kind,
    in exif: Exif
  ) -> Detail? {
    let wanted = tags[kind, default: []]
    let fields = exif.entries
      .map(\.field)
      .filter { wanted.contains($0.tag) }
    guard !fields.isEmpty else {
      return nil
    }
    let words = fields.compactMap(\.text)
      .map {
        $0.trimmingCharacters(
          in: .whitespaces
        )
      }
      .filter { !$0.isEmpty }
    let when = kind == .date
      ? taken(exif).map { [When.shown($0)] }
      : nil
    let shown = when ?? unique(words)
    return shown.isEmpty || kind == .identity
      ? .count(fields.count)
      : .text(shown.joined(separator: " "))
  }

  /// When the photo was taken: the
  /// original time, else when it was
  /// digitized or last changed.
  static func taken(
    _ exif: Exif
  ) -> String? {
    let places: [(UInt16, Exif.Place)] = [
      (0x9003, .capture),
      (0x9004, .capture),
      (0x0132, .main),
    ]
    return places.lazy
      .compactMap {
        exif.field($0.0, in: $0.1)?.text
      }
      .first { !$0.isEmpty }
  }

  /// `words` without repeats, in order.
  static func unique(
    _ words: [String]
  ) -> [String] {
    words.reduce(into: []) {
      if !$0.contains($1) { $0.append($1) }
    }
  }
}
