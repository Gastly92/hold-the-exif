import Foundation

/// A WebP file split into its chunks, as
/// stored: nothing decoded or re-encoded,
/// so writing it back gives the same bytes
/// for every chunk kept.
struct WebPFile: Equatable {
  /// Why bytes couldn't be read as a WebP.
  enum Failure: Error, Equatable {
    /// They don't start like a WebP.
    case notWebP
    /// They start like one, but a chunk is
    /// cut short or malformed.
    case damaged
  }

  /// One chunk: its type and its data.
  struct Chunk: Equatable {
    /// Its four characters, e.g. "VP8X".
    let type: String
    let data: [UInt8]
  }

  /// Chunks holding pixels: lossy or
  /// lossless.
  static let pixelTypes: Set = [
    "VP8 ", "VP8L",
  ]

  /// Every chunk, in order.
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
    guard FileKind(bytes) == .webp else {
      throw Failure.notWebP
    }
    // The size counts what follows it.
    let end = 8 + Little(bytes).number(4)
    guard end >= 12, end <= bytes.count
    else { throw Failure.damaged }
    chunks = try Self.chunks(
      in: bytes, from: 12, upTo: end
    )
    trailer = Array(bytes[end...])
  }

  /// The chunks in `bytes` from `start`
  /// up to `end`, in order.
  static func chunks(
    in bytes: [UInt8],
    from start: Int,
    upTo end: Int
  ) throws -> [Chunk] {
    var spot = start
    var found: [Chunk] = []
    while spot < end {
      let (chunk, next) = try chunk(
        at: spot, in: bytes, upTo: end
      )
      spot = next
      found.append(chunk)
    }
    return found
  }

  /// Whether there's a picture the app can
  /// show: a size it can read, and pixel
  /// data, in the file or in every frame
  /// of an animation. Only an extended
  /// file (VP8X first) holds more than its
  /// pixels.
  var hasPicture: Bool {
    let extended = chunks.first?.type
      == "VP8X"
    let frames = chunks.filter {
      $0.type == "ANMF"
    }
    let moving = !frames.isEmpty
      && frames.allSatisfy(\.isFrame)
    let still = frames.isEmpty
      && chunks.contains(where: \.hasPixels)
    return sides != nil && (still || moving)
      && (extended || chunks.count == 1)
  }

  /// How many pixels the picture has, as
  /// its first chunk says (0: unreadable).
  var pixels: Int {
    sides.map { $0.wide * $0.high } ?? 0
  }

  /// The file as bytes: the header with
  /// the size as it is now, each chunk,
  /// then the trailer.
  var bytes: [UInt8] {
    let all = chunks.flatMap(\.bytes)
    return Array("RIFF".utf8)
      + Little.four(all.count + 4)
      + Array("WEBP".utf8) + all + trailer
  }

  /// The picture's width and height, from
  /// the first chunk: at most 2^24 each,
  /// and never 0.
  private var sides: (
    wide: Int, high: Int
  )? {
    guard let head = chunks.first else {
      return nil
    }
    let data = head.data
    let read = Little(data)
    // Each side less one, as VP8X and
    // VP8L store them.
    let less: (Int, Int)?
    switch head.type {
    case "VP8X" where data.count >= 10:
      less = (
        read.number(4, count: 3),
        read.number(7, count: 3)
      )
    case "VP8L" where data.count >= 5
      && data[0] == 0x2F:
      // 14 bits each.
      let bits = read.number(1)
      less = (
        bits & 0x3FFF, bits >> 14 & 0x3FFF
      )
    case "VP8 " where data.count >= 10
      && data[3..<6] == [0x9D, 0x01, 0x2A]:
      // 14 bits each, after a start code.
      let wide = read.number(6, count: 2)
      let high = read.number(8, count: 2)
      less = (
        wide & 0x3FFF - 1, high & 0x3FFF - 1
      )
    default:
      less = nil
    }
    return less.flatMap {
      $0.0 >= 0 && $0.1 >= 0
        ? ($0.0 + 1, $0.1 + 1) : nil
    }
  }

  /// The chunk at `spot` in `bytes`, and
  /// where the next one starts (after a
  /// padding byte, if its size is odd),
  /// none reaching past `limit`.
  private static func chunk(
    at spot: Int,
    in bytes: [UInt8],
    upTo limit: Int
  ) throws -> (Chunk, Int) {
    guard spot + 8 <= limit else {
      throw Failure.damaged
    }
    let size = Little(bytes)
      .number(spot + 4)
    let start = spot + 8
    let end = start + size
    let name = bytes[spot..<spot + 4]
    let printable = name.allSatisfy {
      (0x20...0x7E).contains($0)
    }
    guard end <= limit, printable,
      let type = String(
        bytes: name, encoding: .ascii
      )
    else { throw Failure.damaged }
    let chunk = Chunk(
      type: type,
      data: Array(bytes[start..<end])
    )
    let next = end + size % 2
    return (chunk, min(next, limit))
  }
}

extension WebPFile.Chunk {
  /// Whether it holds pixels itself.
  var hasPixels: Bool {
    WebPFile.pixelTypes.contains(type)
  }

  /// The chunks inside an animation's
  /// frame (ANMF), after its place, size
  /// and timing in 16 bytes: its pixels,
  /// transparency, and whatever else was
  /// put there. Nil if it isn't a frame,
  /// or they can't be read.
  var inside: [Self]? {
    guard type == "ANMF", data.count >= 16
    else { return nil }
    return try? WebPFile.chunks(
      in: data, from: 16, upTo: data.count
    )
  }

  /// Whether it's a frame with pixels.
  var isFrame: Bool {
    inside?.contains(where: \.hasPixels)
      == true
  }

  /// What a frame holds besides its
  /// pixels and transparency: nothing
  /// WebP defines.
  var extras: [Self] {
    (inside ?? []).filter {
      !$0.hasPixels && $0.type != "ALPH"
    }
  }

  /// A frame without its `extras`; any
  /// other chunk as it is.
  var bare: Self {
    guard let inside else {
      return self
    }
    let kept = inside.filter {
      $0.hasPixels || $0.type == "ALPH"
    }
    let head = Array(data.prefix(16))
    return Self(
      type: type,
      data: head + kept.flatMap(\.bytes)
    )
  }

  /// The chunk as stored: its type, size
  /// and data, padded to an even size.
  var bytes: [UInt8] {
    let pad = [UInt8](
      repeating: 0, count: data.count % 2
    )
    return Array(type.utf8)
      + Little.four(data.count) + data + pad
  }

  /// An extended header (VP8X) saying
  /// whether there's EXIF, and no XMP; any
  /// other chunk as it is.
  func marked(exif: Bool) -> Self {
    guard type == "VP8X",
      let flags = data.first
    else { return self }
    let kept = flags & 0xF3
      | (exif ? 0x08 : 0)
    return Self(
      type: type,
      data: [kept] + data.dropFirst()
    )
  }
}

/// Little-endian numbers in bytes.
private struct Little {
  let bytes: [UInt8]

  init(_ bytes: [UInt8]) {
    self.bytes = bytes
  }

  /// The `count` bytes at `spot` as a
  /// number.
  func number(
    _ spot: Int, count: Int = 4
  ) -> Int {
    bytes[spot..<spot + count].reversed()
      .reduce(0) { $0 << 8 | Int($1) }
  }

  /// `value` as four bytes.
  static func four(_ value: Int) -> [UInt8] {
    [0, 8, 16, 24].map {
      UInt8((value >> $0) & 0xFF)
    }
  }
}
