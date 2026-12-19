import Foundation

/// A JPEG file split into its segments, as
/// stored: nothing decoded or re-encoded,
/// so writing it back gives the same bytes
/// for every segment kept.
struct JPEGFile: Equatable {
  /// Why bytes couldn't be read as a JPEG.
  enum Failure: Error, Equatable {
    /// They don't start like a JPEG.
    case notJPEG
    /// They start like one, but a segment
    /// is cut short or malformed.
    case damaged
  }

  /// One marker and what follows it.
  struct Segment: Equatable {
    /// The byte after 0xFF, e.g. 0xE1 for
    /// APP1.
    let marker: UInt8
    /// The segment's contents, without the
    /// marker and length.
    let payload: [UInt8]
    /// After a start of scan (SOS) only:
    /// the compressed pixel data.
    let scan: [UInt8]

    init(
      marker: UInt8,
      payload: [UInt8] = [],
      scan: [UInt8] = []
    ) {
      self.marker = marker
      self.payload = payload
      self.scan = scan
    }

    /// An application segment (APP0 to
    /// APP15), where metadata lives.
    var isApp: Bool {
      (0xE0...0xEF).contains(marker)
    }

    /// A comment (COM).
    var isComment: Bool { marker == 0xFE }

    /// Neither: tables, frame and scan
    /// headers and pixel data, which make
    /// up the picture itself.
    var isImage: Bool {
      !isApp && !isComment
    }

    /// Whether the payload starts with
    /// `prefix` (e.g. "Exif\0\0").
    func starts(
      with prefix: [UInt8]
    ) -> Bool {
      payload.starts(with: prefix)
    }

    /// No length follows these markers.
    var standsAlone: Bool {
      marker == 0x01
        || (0xD0...0xD7).contains(marker)
    }
  }

  /// Every segment between start of image
  /// and end of image, in order.
  let segments: [Segment]
  /// Bytes after end of image, such as a
  /// second picture (a depth or gain map).
  let trailer: [UInt8]

  init(
    segments: [Segment],
    trailer: [UInt8] = []
  ) {
    self.segments = segments
    self.trailer = trailer
  }

  /// Frame header markers (SOF0 to SOF15;
  /// C4, C8 and CC are other segments).
  private static let frames = Set<UInt8>(
    0xC0...0xCF
  )
  .subtracting([0xC4, 0xC8, 0xCC])

  /// Whether there's a picture to show: a
  /// frame header and a scan with data.
  var hasPicture: Bool {
    let frame = segments.contains {
      Self.frames.contains($0.marker)
    }
    let scan = segments.contains {
      $0.marker == 0xDA && !$0.scan.isEmpty
    }
    return frame && scan
  }

  /// How many pixels the picture has, as
  /// its frame header says (0: no header).
  var pixels: Int {
    let frame = segments.first {
      Self.frames.contains($0.marker)
    }
    let head = frame?.payload ?? []
    guard head.count >= 5 else {
      return 0
    }
    let height = Int(head[1]) << 8
      | Int(head[2])
    let width = Int(head[3]) << 8
      | Int(head[4])
    return width * height
  }

  /// Reads `bytes`, or throws `Failure`.
  init(bytes: [UInt8]) throws {
    guard bytes.starts(with: [0xFF, 0xD8])
    else { throw Failure.notJPEG }
    var reader = Reader(bytes: bytes)
    var found: [Segment] = []
    while let segment = try reader.next() {
      found.append(segment)
    }
    segments = found
    trailer = Array(bytes[reader.spot...])
  }

  /// The file as bytes: each segment as
  /// read, then end of image and the
  /// trailer.
  var bytes: [UInt8] {
    var out: [UInt8] = [0xFF, 0xD8]
    for segment in segments {
      out += [0xFF, segment.marker]
      if !segment.standsAlone {
        let size = segment.payload.count + 2
        out += [
          UInt8(size >> 8),
          UInt8(size & 0xFF),
        ]
        out += segment.payload
      }
      out += segment.scan
    }
    return out + [0xFF, 0xD9] + trailer
  }

  /// Every segment that makes up the
  /// picture (`Segment.isImage`), as bytes,
  /// to tell whether two files hold the
  /// same compressed pixels.
  var imageBytes: [UInt8] {
    Self(
      segments: segments.filter(\.isImage)
    )
    .bytes
  }
}

/// Walks a JPEG's segments.
private struct Reader {
  let bytes: [UInt8]
  /// Past start of image.
  private(set) var spot = 2

  init(bytes: [UInt8]) {
    self.bytes = bytes
  }

  /// The next segment, or nil spot end of
  /// image (with `spot` just past it).
  mutating func next() throws
    -> JPEGFile.Segment? {
    guard bytes[safe: spot] == 0xFF
    else { throw JPEGFile.Failure.damaged }
    // Fill bytes may pad a marker.
    while bytes[safe: spot] == 0xFF {
      spot += 1
    }
    guard spot < bytes.count else {
      throw JPEGFile.Failure.damaged
    }
    let marker = bytes[spot]
    spot += 1
    if marker == 0xD9 {
      return nil
    }
    let bare = JPEGFile.Segment(
      marker: marker
    )
    if bare.standsAlone {
      return bare
    }
    let payload = try lengthPrefixed()
    let scan = marker == 0xDA ? pixels() : []
    return JPEGFile.Segment(
      marker: marker,
      payload: payload,
      scan: scan
    )
  }

  /// A two-byte length (counting itself),
  /// then that many bytes less two.
  private mutating func lengthPrefixed()
    throws -> [UInt8] {
    guard spot + 2 <= bytes.count else {
      throw JPEGFile.Failure.damaged
    }
    let size = Int(bytes[spot]) << 8
      | Int(bytes[spot + 1])
    let end = spot + size
    guard size >= 2, end <= bytes.count
    else {
      throw JPEGFile.Failure.damaged
    }
    let payload = Array(
      bytes[spot + 2..<end]
    )
    spot = end
    return payload
  }

  /// Compressed data after a scan header,
  /// up to the next marker: 0xFF is
  /// followed there only by 0x00 (a
  /// literal 0xFF), a restart marker or
  /// more 0xFF padding.
  private mutating func pixels() -> [UInt8] {
    let start = spot
    while spot + 1 < bytes.count {
      let next = bytes[spot + 1]
      let inData = next == 0x00
        || (0xD0...0xD7).contains(next)
      if bytes[spot] != 0xFF || inData {
        spot += bytes[spot] == 0xFF ? 2 : 1
      } else {
        break
      }
    }
    if spot + 1 >= bytes.count {
      spot = bytes.count
    }
    return Array(bytes[start..<spot])
  }
}
