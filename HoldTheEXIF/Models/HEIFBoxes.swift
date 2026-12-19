import Foundation

/// Reads big-endian numbers, types and
/// boxes from bytes, throwing when they
/// run short.
struct BoxReader {
  /// Most boxes read from one place.
  private static let maxBoxes = 10_000

  private let bytes: ArraySlice<UInt8>
  private var spot: Int

  init(_ bytes: [UInt8]) {
    self.bytes = bytes[...]
    spot = 0
  }

  /// What's left to read.
  var rest: ArraySlice<UInt8> {
    bytes.dropFirst(spot)
  }

  /// The next `count` bytes.
  mutating func take(
    _ count: Int
  ) throws -> ArraySlice<UInt8> {
    let start = bytes.startIndex + spot
    guard count >= 0,
      count <= bytes.count - spot
    else { throw HEIFFile.Failure.damaged }
    spot += count
    return bytes[start..<start + count]
  }

  /// A big-endian number `size` bytes long
  /// (0 to 8; 0 reads nothing).
  mutating func number(
    _ size: Int
  ) throws -> Int {
    guard size <= 8 else {
      throw HEIFFile.Failure.damaged
    }
    let raw = try take(size).reduce(
      UInt64(0)
    ) { $0 << 8 | UInt64($1) }
    guard raw <= UInt64(Int.max) else {
      throw HEIFFile.Failure.damaged
    }
    return Int(raw)
  }

  /// An item ID: 4 bytes if `wide`, else 2.
  mutating func id(
    wide: Bool
  ) throws -> UInt32 {
    UInt32(try number(wide ? 4 : 2))
  }

  /// A four-letter type, one character a
  /// byte (ISO Latin 1 has them all).
  mutating func type() throws -> String {
    String(
      bytes: try take(4),
      encoding: .isoLatin1
    ) ?? ""
  }

  /// A full box's version and flags.
  mutating func full() throws -> (
    version: Int, flags: UInt32
  ) {
    let version = try number(1)
    return (version, UInt32(try number(3)))
  }

  /// UTF-8 text up to a 0 byte (or the
  /// end), which is skipped; empty if it
  /// isn't UTF-8.
  mutating func text() -> String {
    let found = rest.prefix { $0 != 0 }
    spot += min(found.count + 1, rest.count)
    return String(
      bytes: found, encoding: .utf8
    ) ?? ""
  }

  /// Every box in `bytes`, in order.
  static func boxes(
    _ bytes: ArraySlice<UInt8>
  ) throws -> [HEIFFile.Box] {
    var read = Self(Array(bytes))
    var found: [HEIFFile.Box] = []
    while !read.rest.isEmpty {
      guard found.count < maxBoxes else {
        throw HEIFFile.Failure.damaged
      }
      var size = try read.number(4)
      let type = try read.type()
      var head = 8
      if size == 1 {
        size = try read.number(8)
        head = 16
      } else if size == 0 {
        size = read.rest.count + head
      }
      guard size >= head else {
        throw HEIFFile.Failure.damaged
      }
      let body = try read.take(size - head)
      found.append(
        HEIFFile.Box(
          type: type, body: Array(body)
        )
      )
    }
    return found
  }
}

/// Writes boxes: a header, then contents.
enum BoxWriter {
  /// A box of `type` holding `body`.
  static func box(
    _ type: String,
    _ body: [UInt8]
  ) -> [UInt8] {
    number(body.count + 8, 4)
      + code(type) + body
  }

  /// A four-letter type as bytes, one a
  /// character, as `BoxReader.type()` reads
  /// it.
  static func code(
    _ type: String
  ) -> [UInt8] {
    type.unicodeScalars.map {
      UInt8(truncatingIfNeeded: $0.value)
    }
  }

  /// A full box of version 0 with no
  /// flags.
  static func full(
    _ type: String,
    _ body: [UInt8]
  ) -> [UInt8] {
    full(type, version: 0, flags: 0, body)
  }

  /// A full box: a box whose contents start
  /// with a version and flags.
  static func full(
    _ type: String,
    version: Int,
    flags: UInt32,
    _ body: [UInt8]
  ) -> [UInt8] {
    box(
      type,
      number(version, 1)
        + number(Int(flags), 3) + body
    )
  }

  /// `value` big-endian in `size` bytes.
  static func number(
    _ value: Int,
    _ size: Int
  ) -> [UInt8] {
    (0..<size).reversed().map {
      UInt8(
        truncatingIfNeeded: value >> ($0 * 8)
      )
    }
  }

  /// Text and a 0 byte.
  static func text(
    _ text: String
  ) -> [UInt8] {
    Array(text.utf8) + [0]
  }
}
