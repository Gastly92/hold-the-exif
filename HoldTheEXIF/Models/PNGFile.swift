import Foundation

/// A PNG file split into its chunks, as
/// stored: nothing decoded or re-encoded,
/// so writing it back gives the same bytes
/// for every chunk kept.
struct PNGFile: Equatable {
  /// Why bytes couldn't be read as a PNG.
  enum Failure: Error, Equatable {
    /// They don't start like a PNG.
    case notPNG
    /// They start like one, but a chunk is
    /// cut short, malformed or fails its
    /// checksum.
    case damaged
  }

  /// One chunk: its type and its data.
  struct Chunk: Equatable {
    /// Its four letters, e.g. "IDAT".
    let type: String
    let data: [UInt8]
  }

  /// What every PNG starts with.
  static let signature: [UInt8] = [
    0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A,
    0x1A, 0x0A,
  ]

  /// The critical chunks the app knows:
  /// any other critical one (its first
  /// letter a capital) could change the
  /// picture in a way it can't check.
  private static let known: Set<String> = [
    "IHDR", "PLTE", "IDAT",
  ]

  /// Every chunk before the end (IEND),
  /// in order.
  let chunks: [Chunk]
  /// Bytes after the end.
  let trailer: [UInt8]

  init(
    chunks: [Chunk],
    trailer: [UInt8] = []
  ) {
    self.chunks = chunks
    self.trailer = trailer
  }

  /// Reads `bytes`, or throws `Failure`.
  init(bytes: [UInt8]) throws {
    guard bytes.starts(with: Self.signature)
    else { throw Failure.notPNG }
    var spot = Self.signature.count
    var found: [Chunk] = []
    while true {
      let (chunk, next) = try Self.chunk(
        at: spot, in: bytes
      )
      spot = next
      if chunk.type == "IEND" {
        break
      }
      found.append(chunk)
    }
    chunks = found
    trailer = Array(bytes[spot...])
  }

  /// Whether there's a picture the app can
  /// show: a header first, pixel data, and
  /// no critical chunk it doesn't know.
  var hasPicture: Bool {
    let unknown = chunks.contains {
      $0.isCritical
        && !Self.known.contains($0.type)
    }
    let data = chunks.contains {
      $0.type == "IDAT"
    }
    return sides != nil && data && !unknown
  }

  /// How many pixels the picture has, as
  /// its header says (0: no usable one).
  var pixels: Int {
    sides.map { $0.wide * $0.high } ?? 0
  }

  /// The picture's width and height, from
  /// a header first, if PNG allows them:
  /// 1 to 2^31 - 1 each, so multiplying
  /// them can't overflow.
  private var sides: (
    wide: Int, high: Int
  )? {
    guard let head = chunks.first,
      head.type == "IHDR",
      head.data.count == 13
    else { return nil }
    let read = Bytes(head.data)
    let wide = read.number(0)
    let high = read.number(4)
    let allowed = 1...Int(Int32.max)
    guard allowed.contains(wide),
      allowed.contains(high)
    else { return nil }
    return (wide, high)
  }

  /// The file as bytes: the signature,
  /// each chunk with a fresh checksum, the
  /// end, then the trailer.
  var bytes: [UInt8] {
    let end = Chunk(type: "IEND", data: [])
    let all = (chunks + [end])
      .flatMap(\.bytes)
    return Self.signature + all + trailer
  }

  /// The chunk at `spot` in `bytes`, and
  /// where the next one starts; damaged if
  /// its checksum doesn't match, or it's
  /// an end that isn't empty.
  private static func chunk(
    at spot: Int,
    in bytes: [UInt8]
  ) throws -> (Chunk, Int) {
    guard spot + 12 <= bytes.count else {
      throw Failure.damaged
    }
    let size = Bytes(bytes).number(spot)
    let start = spot + 8
    let end = start + size
    let name = bytes[spot + 4..<start]
    let letters = name.allSatisfy {
      (0x41...0x5A).contains($0 & 0xDF)
    }
    guard size <= Int(Int32.max),
      end + 4 <= bytes.count, letters,
      let type = String(
        bytes: name, encoding: .ascii
      )
    else { throw Failure.damaged }
    let body = Array(bytes[spot + 4..<end])
    let sum = Bytes(bytes).number(end)
    guard sum == Int(Chunk.crc(body)),
      type != "IEND" || size == 0
    else { throw Failure.damaged }
    let chunk = Chunk(
      type: type,
      data: Array(bytes[start..<end])
    )
    return (chunk, end + 4)
  }
}

extension PNGFile.Chunk {
  /// CRC-32's table (ISO 3309), as PNG
  /// uses it.
  private static let table: [UInt32] =
    (0..<256).map { entry(UInt32($0)) }

  /// Critical: its first letter is a
  /// capital, so a reader can't skip it.
  var isCritical: Bool {
    type.first?.isUppercase == true
  }

  /// The chunk as stored: its length, type,
  /// data and checksum.
  var bytes: [UInt8] {
    let body = Array(type.utf8) + data
    return Bytes.big(data.count)
      + body + Bytes.big(Int(Self.crc(body)))
  }

  /// A text chunk's keyword (tEXt, zTXt
  /// or iTXt), e.g. "Software".
  var keyword: String? {
    guard ["tEXt", "zTXt", "iTXt"]
      .contains(type)
    else { return nil }
    let name = data.prefix { $0 != 0 }
    return String(
      bytes: name, encoding: .isoLatin1
    )
  }

  /// A text chunk's text, when it isn't
  /// compressed.
  var text: String? {
    let rest = data.drop { $0 != 0 }
      .dropFirst()
    switch type {
    case "tEXt":
      return String(
        bytes: rest, encoding: .isoLatin1
      )
    case "iTXt":
      // A flag (0: not compressed), the
      // method, then a language and a
      // translated keyword, each ending
      // in zero.
      guard rest.first == 0 else {
        return nil
      }
      let fields = rest.dropFirst(2)
        .split(
          separator: 0,
          maxSplits: 2,
          omittingEmptySubsequences: false
        )
      return fields.count == 3
        ? String(
          bytes: fields[2], encoding: .utf8
        )
        : nil
    default:
      return nil
    }
  }

  /// A last-modified time (tIME), as EXIF
  /// writes dates.
  var time: String? {
    guard type == "tIME", data.count == 7
    else { return nil }
    let year = Int(data[0]) << 8
      | Int(data[1])
    let all = [year]
      + data.dropFirst(2).map(Int.init)
    let shown = all.map {
      String(format: "%02d", $0)
    }
    let day = shown[0...2]
      .joined(separator: ":")
    let hour = shown[3...]
      .joined(separator: ":")
    return "\(day) \(hour)"
  }

  /// The table's entry for `start`.
  private static func entry(
    _ start: UInt32
  ) -> UInt32 {
    (0..<8).reduce(start) { sum, _ in
      sum & 1 == 1
        ? 0xEDB8_8320 ^ (sum >> 1)
        : sum >> 1
    }
  }

  /// `bytes`' CRC-32.
  static func crc(
    _ bytes: [UInt8]
  ) -> UInt32 {
    ~bytes.reduce(~UInt32(0)) { sum, byte in
      let index = (sum ^ UInt32(byte)) & 0xFF
      return table[Int(index)] ^ (sum >> 8)
    }
  }
}

/// Big-endian numbers in bytes.
private struct Bytes {
  let bytes: [UInt8]

  init(_ bytes: [UInt8]) {
    self.bytes = bytes
  }

  /// The four bytes at `spot` as a number.
  func number(_ spot: Int) -> Int {
    bytes[spot..<spot + 4].reduce(0) {
      $0 << 8 | Int($1)
    }
  }

  /// `value` as four bytes.
  static func big(_ value: Int) -> [UInt8] {
    [24, 16, 8, 0].map {
      UInt8((value >> $0) & 0xFF)
    }
  }
}
