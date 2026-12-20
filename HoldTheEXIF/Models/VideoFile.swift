import Foundation

/// A QuickTime (MOV) or MP4 video's
/// structure: its top-level boxes, and the
/// movie box describing the picture and
/// sound, read whole. The picture and sound
/// themselves are left where they are.
struct VideoFile: Equatable, Sendable {
  enum Failure: Error {
    case damaged
  }

  /// A box: its type, where it starts in
  /// the file, its header's and its whole
  /// size, and the boxes inside it.
  struct Box: Equatable, Sendable {
    let type: String
    let start: Int
    let head: Int
    let size: Int
    var boxes: [Self] = []

    /// Where its contents are in the file.
    var body: Range<Int> {
      start + head..<start + size
    }

    /// The first box inside it of `type`.
    func first(_ type: String) -> Self? {
      boxes.first { $0.type == type }
    }

    /// The boxes inside it of `type`.
    func all(_ type: String) -> [Self] {
      boxes.filter { $0.type == type }
    }
  }

  /// Boxes that hold only other boxes.
  private static let containers: Set<
    String
  > = [
    "moov", "trak", "mdia", "minf", "stbl",
    "edts", "dinf", "udta", "ilst",
  ]
  /// Most boxes read, so a damaged file
  /// can't keep the reader busy.
  private static let maxBoxes = 100_000

  /// The file's size, in bytes.
  let size: Int
  /// The top-level boxes, in order.
  let boxes: [Box]
  /// The movie box, with what's inside.
  let moov: Box
  /// The movie box as stored, from its
  /// header on.
  let movie: [UInt8]
  /// Whether it's a QuickTime movie (MOV)
  /// rather than an MP4.
  let isQuickTime: Bool

  /// Reads `source`: an ISO media file with
  /// a file type box first and one movie
  /// box no bigger than `Opening.limit`.
  init(_ source: some ByteSource) throws {
    size = source.size
    var found: [Box] = []
    var spot = 0
    while spot < size {
      guard found.count < Self.maxBoxes
      else { throw Failure.damaged }
      let end = min(spot + 16, size)
      let box = try Self.box(
        source.read(spot..<end)[...],
        at: spot,
        limit: size
      )
      found.append(box)
      spot += box.size
    }
    let movies = found.filter {
      $0.type == "moov"
    }
    // Fragments (moof) describe samples a
    // movie box doesn't: not read.
    let types = found.map(\.type)
    guard types.first == "ftyp",
      !types.contains("moof"),
      movies.count == 1,
      let top = movies.first,
      top.size <= Opening.limit
    else { throw Failure.damaged }
    movie = try source.read(
      top.start..<top.start + top.size
    )
    boxes = found
    moov = try Self.inside(
      top, of: movie, base: top.start
    )
    let brand = try source.read(8..<12)
    isQuickTime = brand
      == BoxWriter.code("qt  ")
  }

  /// Its format's short name.
  var format: String {
    isQuickTime ? "MOV" : "MP4"
  }

  /// The movie box's bytes in `range` of
  /// the file (none outside it).
  func bytes(
    _ range: Range<Int>
  ) -> ArraySlice<UInt8> {
    Self.slice(
      movie,
      base: moov.start,
      range
    )
  }

  /// The box whose header starts `bytes`,
  /// found at `start` in the file, ending
  /// by `limit`.
  private static func box(
    _ bytes: ArraySlice<UInt8>,
    at start: Int,
    limit: Int
  ) throws -> Box {
    var reader = BoxReader(Array(bytes))
    var length = try reader.number(4)
    let type = try reader.type()
    var head = 8
    if length == 1 {
      length = try reader.number(8)
      head = 16
    } else if length == 0 {
      length = limit - start
    }
    guard length >= head,
      length <= limit - start
    else { throw Failure.damaged }
    return Box(
      type: type,
      start: start,
      head: head,
      size: length
    )
  }

  /// `box` with the boxes inside it read
  /// from `bytes` (which start at `base` in
  /// the file), if it holds any.
  private static func inside(
    _ box: Box,
    of bytes: [UInt8],
    base: Int,
    inList: Bool = false
  ) throws -> Box {
    var first = box.body.lowerBound
    if box.type == "meta" {
      // QuickTime's has no version and
      // flags: its handler box comes first.
      let type = Self.slice(
        bytes,
        base: base,
        first + 4..<first + 8
      )
      first += Array(type)
        == BoxWriter.code("hdlr") ? 0 : 4
    } else if !inList,
      !containers.contains(box.type) {
      return box
    }
    var found: [Box] = []
    var spot = first
    let end = box.body.upperBound
    // Up to 7 bytes left (QuickTime ends
    // some lists with 4 zero bytes) hold
    // no box.
    while end - spot >= 8 {
      guard found.count < maxBoxes else {
        throw Failure.damaged
      }
      let head = Self.slice(
        bytes,
        base: base,
        spot..<min(spot + 16, end)
      )
      let one = try Self.box(
        head, at: spot, limit: end
      )
      found.append(
        try inside(
          one,
          of: bytes,
          base: base,
          inList: box.type == "ilst"
        )
      )
      spot += one.size
    }
    var read = box
    read.boxes = found
    return read
  }

  /// `bytes` (starting at `base` in the
  /// file) in `range` of the file.
  private static func slice(
    _ bytes: [UInt8],
    base: Int,
    _ range: Range<Int>
  ) -> ArraySlice<UInt8> {
    let low = max(range.lowerBound - base, 0)
    let high = min(
      range.upperBound - base, bytes.count
    )
    guard low < high else {
      return []
    }
    return bytes[low..<high]
  }
}
