import Foundation

/// One field of a TIFF directory, as EXIF
/// stores it.
struct TIFFField: Equatable {
  /// A field's value, by TIFF type.
  enum Value: Equatable {
    /// ASCII text (type 2).
    case text(String)
    /// Unsigned numbers (SHORT 3, LONG 4).
    case numbers([UInt32])
    /// Fractions (RATIONAL 5), as
    /// numerator and denominator.
    case fractions([UInt32])
    /// Anything else, as stored.
    case bytes([UInt8])
  }

  let tag: UInt16
  let value: Value

  /// The value as text, if it's text.
  var text: String? {
    guard case .text(let text) = value else {
      return nil
    }
    return text
  }

  /// The first number, if it's a number.
  var number: UInt32? {
    guard case .numbers(let all) = value
    else { return nil }
    return all.first
  }

  /// The value as text for the technical
  /// view: text as stored, numbers and
  /// fractions (e.g. "1/250") spaced; nil
  /// for raw bytes.
  var shown: String? {
    switch value {
    case .text(let text):
      text
    case .numbers(let all):
      all.map(String.init)
        .joined(separator: " ")
    case .fractions(let all):
      stride(
        from: 0, to: all.count - 1, by: 2
      )
      .map { "\(all[$0])/\(all[$0 + 1])" }
      .joined(separator: " ")
    case .bytes:
      nil
    }
  }

  /// How many raw bytes the value holds (0
  /// unless it's raw bytes).
  var size: Int {
    guard case .bytes(let raw) = value else {
      return 0
    }
    return raw.count
  }

  /// The fractions as decimals.
  var decimals: [Double] {
    guard case .fractions(let all) = value
    else { return [] }
    return stride(
      from: 0, to: all.count - 1, by: 2
    )
    .map {
      let over = Double(all[$0 + 1])
      return over == 0
        ? 0 : Double(all[$0]) / over
    }
  }
}

/// Reads TIFF directories (as inside an
/// EXIF segment), safely: offsets out of
/// range or looping back give nothing
/// rather than a crash.
struct TIFFReader {
  /// Most fields read from one directory.
  private static let maxFields = 1000
  /// Bytes per value, by TIFF type (1 BYTE
  /// to 12 DOUBLE).
  private static let sizes = [
    1, 1, 1, 2, 4, 8, 1, 1, 2, 4, 8, 4, 8,
  ]

  private let bytes: [UInt8]
  private let little: Bool

  /// Reads `bytes`, which start with a TIFF
  /// header; nil if they don't.
  init?(bytes: [UInt8]) {
    guard bytes.count >= 8 else {
      return nil
    }
    switch (bytes[0], bytes[1]) {
    case (0x49, 0x49):
      little = true
    case (0x4D, 0x4D):
      little = false
    default:
      return nil
    }
    self.bytes = bytes
    guard number(at: 2, size: 2) == 42 else {
      return nil
    }
  }

  /// Where the first directory starts.
  var first: Int {
    number(at: 4, size: 4) ?? 0
  }

  /// The fields of the directory at
  /// `offset`, and where the next one
  /// starts (0 for none).
  func directory(
    at offset: Int
  ) -> (fields: [TIFFField], next: Int) {
    guard offset >= 8,
      let count = number(at: offset, size: 2)
    else { return ([], 0) }
    let shown = min(count, Self.maxFields)
    let fields = (0..<shown).compactMap {
      field(at: offset + 2 + $0 * 12)
    }
    let after = offset + 2 + count * 12
    let next = number(at: after, size: 4)
    return (fields, next ?? 0)
  }

  /// Bytes `count` long at `offset`, if
  /// they're all there.
  func slice(
    at offset: Int,
    count: Int
  ) -> [UInt8]? {
    guard offset >= 0, count >= 0,
      offset + count <= bytes.count
    else { return nil }
    return Array(
      bytes[offset..<offset + count]
    )
  }

  /// The 12-byte field entry at `offset`.
  private func field(at offset: Int)
    -> TIFFField? {
    let read = {
      number(at: offset + $0, size: $1)
    }
    guard let tag = read(0, 2),
      let type = read(2, 2),
      let count = read(4, 4)
    else { return nil }
    let unit = Self.sizes[safe: type] ?? 1
    let total = unit * count
    let start = total <= 4
      ? offset + 8
      : number(at: offset + 8, size: 4) ?? -1
    let raw = slice(at: start, count: total)
    return raw.map {
      TIFFField(
        tag: UInt16(tag),
        value: value(
          $0, type: type, unit: unit
        )
      )
    }
  }

  /// `raw` read as TIFF type `type`.
  private func value(
    _ raw: [UInt8],
    type: Int,
    unit: Int
  ) -> TIFFField.Value {
    switch type {
    case 2:
      let text = raw.prefix { $0 != 0 }
      let utf8 = String(
        bytes: text, encoding: .utf8
      )
      return .text(utf8 ?? "")
    case 3, 4:
      return .numbers(
        numbers(raw, unit: unit)
      )
    case 5:
      return .fractions(
        numbers(raw, unit: 4)
      )
    default:
      return .bytes(raw)
    }
  }

  /// `raw` as numbers `unit` bytes each.
  private func numbers(
    _ raw: [UInt8],
    unit: Int
  ) -> [UInt32] {
    stride(from: 0, to: raw.count, by: unit)
      .map {
        UInt32(
          Self.number(
            Array(raw[$0..<$0 + unit]),
            little: little
          )
        )
      }
  }

  /// The unsigned number `size` bytes long
  /// at `offset`, if it's all there.
  private func number(
    at offset: Int,
    size: Int
  ) -> Int? {
    slice(at: offset, count: size).map {
      Self.number($0, little: little)
    }
  }

  /// `raw` as one unsigned number.
  private static func number(
    _ raw: [UInt8],
    little: Bool
  ) -> Int {
    let ordered = little
      ? raw.reversed() : raw
    return ordered.reduce(0) {
      $0 << 8 | Int($1)
    }
  }
}

extension Array {
  /// The element at `index`, or nil if
  /// it's out of range.
  subscript(safe index: Int) -> Element? {
    indices.contains(index)
      ? self[index] : nil
  }
}
