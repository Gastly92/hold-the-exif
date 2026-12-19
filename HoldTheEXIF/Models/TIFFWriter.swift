import Foundation

/// What a TIFF field holds when written.
indirect enum TIFFEntry: Sendable {
  /// ASCII text, NUL-terminated.
  case text(String)
  /// One SHORT.
  case short(UInt16)
  /// One LONG.
  case long(UInt32)
  /// RATIONALs, as numerator and
  /// denominator pairs.
  case fractions([UInt32])
  /// A LONG offset to this directory.
  case directory(TIFFDirectory)
  /// A LONG offset to these bytes.
  case blob([UInt8])
  /// Bytes of no set type (UNDEFINED).
  case bytes([UInt8])
}

/// A TIFF directory to write: fields, and
/// directories they point to.
struct TIFFDirectory: Sendable {
  var fields: [
    (tag: UInt16, entry: TIFFEntry)
  ]
  /// The directory after this one (IFD1
  /// after IFD0).
  var next: [Self] = []
}

/// Writes TIFF data, big-endian.
enum TIFFWriter {
  /// A TIFF header and `root`, then
  /// everything it points to.
  static func bytes(
    _ root: TIFFDirectory
  ) -> [UInt8] {
    var out: [UInt8] = [
      0x4D, 0x4D, 0, 42, 0, 0, 0, 8,
    ]
    write(root, into: &out)
    return out
  }

  /// Appends `dir` at the end of `out`:
  /// its entry table, then the values that
  /// don't fit in an entry.
  private static func write(
    _ dir: TIFFDirectory,
    into out: inout [UInt8]
  ) {
    let sorted = dir.fields.sorted {
      $0.tag < $1.tag
    }
    let start = out.count
    let table = 2 + sorted.count * 12 + 4
    out += be(sorted.count, size: 2)
    out += [UInt8](
      repeating: 0, count: table - 2
    )
    let indexed = sorted.enumerated()
    for (index, field) in indexed {
      let spot = start + 2 + index * 12
      let entry = encode(
        field.entry, into: &out
      )
      out.replaceSubrange(
        spot..<spot + 12,
        with: be(Int(field.tag), size: 2)
          + entry
      )
    }
    if let next = dir.next.first {
      let link = start + table - 4
      out.replaceSubrange(
        link..<link + 4,
        with: be(out.count, size: 4)
      )
      write(next, into: &out)
    }
  }

  /// The type, count and value (or offset)
  /// of an entry: 10 bytes. Values over 4
  /// bytes go at the end of `out`.
  private static func encode(
    _ entry: TIFFEntry,
    into out: inout [UInt8]
  ) -> [UInt8] {
    let offset = out.count
    switch entry {
    case .directory(let dir):
      write(dir, into: &out)
      return link(offset)
    case .blob(let raw):
      out += raw
      return link(offset)
    case .text(let text):
      let raw = Array(text.utf8) + [0]
      return place(2, raw, into: &out)
    case .short(let value):
      let raw = be(Int(value), size: 2)
      return place(3, raw, into: &out)
    case .long(let value):
      let raw = be(Int(value), size: 4)
      return place(4, raw, into: &out)
    case .fractions(let all):
      let raw = all.flatMap {
        be(Int($0), size: 4)
      }
      return place(5, raw, into: &out)
    case .bytes(let raw):
      return place(7, raw, into: &out)
    }
  }

  /// A LONG pointing at `offset`.
  private static func link(
    _ offset: Int
  ) -> [UInt8] {
    be(4, size: 2) + be(1, size: 4)
      + be(offset, size: 4)
  }

  /// Type (2 ASCII, 3 SHORT, 4 LONG, 5
  /// RATIONAL or 7 UNDEFINED) and count,
  /// then `raw` itself if it fits in 4
  /// bytes, or its offset.
  private static func place(
    _ type: Int,
    _ raw: [UInt8],
    into out: inout [UInt8]
  ) -> [UInt8] {
    let unit = [3: 2, 4: 4, 5: 8][type] ?? 1
    let head = be(type, size: 2)
      + be(raw.count / unit, size: 4)
    if raw.count <= 4 {
      let pad = 4 - raw.count
      return head + raw
        + [UInt8](repeating: 0, count: pad)
    }
    let offset = out.count
    out += raw
    return head + be(offset, size: 4)
  }

  /// `value` big-endian in `size` bytes.
  private static func be(
    _ value: Int,
    size: Int
  ) -> [UInt8] {
    (0..<size).reversed().map {
      UInt8((value >> ($0 * 8)) & 0xFF)
    }
  }
}
