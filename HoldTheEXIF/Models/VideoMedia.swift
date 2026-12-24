import CryptoKit
import Foundation

/// The picture and sound: tracks, their
/// headers and samples, and a fingerprint
/// of them all that a clean copy must
/// match.
extension VideoFile {
  /// Most chunks or samples a track may
  /// list, so a damaged table can't fill
  /// memory.
  private static let maxEntries = 20_000_000
  /// Bytes read at a time.
  private static let chunk = 1 << 20
  /// A display matrix's corners turned
  /// 90°, 180° and 270° clockwise, and
  /// their EXIF orientations.
  private static let turns: [[Int]: Int] = [
    [0, 1, -1, 0]: 6,
    [-1, 0, 0, -1]: 3,
    [0, -1, 1, 0]: 8,
  ]

  /// Tracks of picture, sound or anything
  /// but timed metadata.
  var mediaTracks: [Box] {
    moov.all("trak").filter {
      handler($0) != "meta"
    }
  }

  /// Timed metadata tracks: metadata kept
  /// alongside the picture, frame by frame.
  var timedTracks: [Box] {
    moov.all("trak").filter {
      handler($0) == "meta"
    }
  }

  /// Where the movie's and each media
  /// track's creation and modification
  /// times are (8 bytes, or 16 in a version
  /// 1 header).
  var times: [Range<Int>] {
    let tracks = mediaTracks.flatMap {
      [
        $0.first("tkhd"),
        $0.first("mdia")?.first("mdhd"),
      ]
    }
    let all = [moov.first("mvhd")] + tracks
    return all.compactMap {
      $0.flatMap(time)
    }
  }

  /// The EXIF orientation the picture is
  /// shown with, from the picture track's
  /// matrix: 1, or 6, 3 or 8 (turned 90°,
  /// 180° or 270° clockwise).
  var turn: Int {
    let corners = picture.map { track in
      [0, 4, 12, 16].map {
        header(track, at: 40 + $0)
      }
    }
    return corners.flatMap {
      Self.turns[$0]
    } ?? 1
  }

  /// The picture's width and height as
  /// stored, in pixels.
  var dimensions: (
    width: Int, height: Int
  )? {
    picture.map {
      (
        header($0, at: 76),
        header($0, at: 80)
      )
    }
  }

  /// How long it plays, in seconds.
  var duration: Double {
    let body = moov.first("mvhd")?.body
    var read = BoxReader(
      Array(bytes(body ?? 0..<0))
    )
    let wide = (try? read.number(1)) == 1
    _ = try? read.take(wide ? 19 : 11)
    let scale = try? read.number(4)
    let length = try? read.number(
      wide ? 8 : 4
    )
    guard let scale, let length, scale > 0
    else { return 0 }
    return Double(length) / Double(scale)
  }

  /// A fingerprint of everything that makes
  /// up the picture and sound: the file
  /// type, the movie's and each media
  /// track's headers (their times left
  /// out), edits and media descriptions
  /// (not their metadata), and every
  /// sample, read from `source`.
  func fingerprint(
    _ source: some ByteSource
  ) throws -> [UInt8] {
    var hash = SHA256()
    if let type = boxes.first {
      let end = type.start + type.size
      let head = try source.read(
        type.start..<end
      )
      hash.update(data: head)
    }
    let heads = mediaTracks.flatMap { trak in
      ["tkhd", "edts"].compactMap(trak.first)
        + media(of: trak)
    }
    for part in moov.all("mvhd") + heads {
      hash.update(data: zeroed(part))
    }
    for track in mediaTracks {
      for range in try samples(of: track) {
        try read(range, from: source) {
          hash.update(data: $0)
        }
      }
    }
    return Array(hash.finalize())
  }

  /// What a track's media box holds but
  /// metadata and free space, which the
  /// clean copy changes.
  private func media(
    of track: Box
  ) -> [Box] {
    let all = track.first("mdia")?.boxes
    return (all ?? []).filter {
      !Self.userData.contains($0.type)
        && $0.type != "free"
    }
  }

  /// Where `track`'s samples are, a chunk
  /// at a time, from its sample table.
  func samples(
    of track: Box
  ) throws -> [Range<Int>] {
    let table = track.first("mdia")?
      .first("minf")?
      .first("stbl")
    guard let table else {
      return []
    }
    let offsets = try chunks(table)
    let runs = try entries(
      table.first("stsc"), width: 12
    )
    let sizes = try sampleSizes(table)
    var found: [Range<Int>] = []
    var next = 0
    var run = 0
    let listed = offsets.enumerated()
    for (index, offset) in listed {
      while run + 1 < runs.count,
        runs[run + 1][0] <= index + 1 {
        run += 1
      }
      let count = runs[safe: run]?[1] ?? 0
      let left = sizes.count - next
      guard count <= left else {
        throw Failure.damaged
      }
      let length = sizes[next..<next + count]
        .reduce(0, +)
      next += count
      guard length <= size - offset else {
        throw Failure.damaged
      }
      found.append(offset..<offset + length)
    }
    return found
  }

  /// A track's handler type, e.g. "vide".
  private func handler(
    _ track: Box
  ) -> String {
    let box = track.first("mdia")?
      .first("hdlr")
    let start = box?.body.lowerBound ?? 0
    return String(
      bytes: bytes(start + 8..<start + 12),
      encoding: .isoLatin1
    ) ?? ""
  }

  /// The first picture track's header.
  private var picture: Box? {
    let track = mediaTracks.first {
      handler($0) == "vide"
    }
    return track?.first("tkhd")
  }

  /// The 4-byte signed number at `place`
  /// in a track header (after a version 1
  /// header's longer times), as 16.16
  /// fixed point: its whole part.
  private func header(
    _ box: Box,
    at place: Int
  ) -> Int {
    let body = box.body.lowerBound
    let wide = bytes(body..<body + 1) == [1]
    let start = body + place
      + (wide ? 12 : 0)
    var read = BoxReader(
      Array(bytes(start..<start + 4))
    )
    let raw = (try? read.number(4)) ?? 0
    let signed = Int32(
      truncatingIfNeeded: raw
    )
    return Int(signed) >> 16
  }

  /// Where a header's times are, if it's
  /// long enough to hold them.
  private func time(
    _ box: Box
  ) -> Range<Int>? {
    let start = box.body.lowerBound
    let wide = bytes(start..<start + 1)
      == [1]
    let end = start + (wide ? 20 : 12)
    guard end <= box.body.upperBound else {
      return nil
    }
    return start + 4..<end
  }

  /// `box` as stored, with every header
  /// time in it set to 0.
  private func zeroed(
    _ box: Box
  ) -> [UInt8] {
    let end = box.start + box.size
    let whole = box.start..<end
    var all = Array(bytes(whole))
    let inside = times.filter {
      whole.contains($0.lowerBound)
    }
    for range in inside {
      let low = range.lowerBound - box.start
      all.replaceSubrange(
        low..<low + range.count,
        with: repeatElement(
          0, count: range.count
        )
      )
    }
    return all
  }

  /// A sample table's chunk offsets, 4
  /// bytes each, or 8 in a 64-bit table.
  private func chunks(
    _ table: Box
  ) throws -> [Int] {
    let found: [[Int]]
    if let wide = table.first("co64") {
      found = try entries(
        wide, width: 8, wide: true
      )
    } else {
      found = try entries(
        table.first("stco"), width: 4
      )
    }
    return found.map { $0[0] }
  }

  /// Every sample's size in bytes, from
  /// its size box: one size for all, or
  /// one each.
  private func sampleSizes(
    _ table: Box
  ) throws -> [Int] {
    guard let box = table.first("stsz")
    else { return [] }
    var read = BoxReader(
      Array(bytes(box.body))
    )
    _ = try read.full()
    let each = try read.number(4)
    let count = try read.number(4)
    guard count <= Self.maxEntries else {
      throw Failure.damaged
    }
    guard each == 0 else {
      return Array(
        repeating: each, count: count
      )
    }
    return try (0..<count).map { _ in
      try read.number(4)
    }
  }

  /// A table box's entries after its count,
  /// each `width` bytes of 4-byte numbers
  /// (one 8-byte number if `wide`).
  private func entries(
    _ box: Box?,
    width: Int,
    wide: Bool = false
  ) throws -> [[Int]] {
    guard let box else {
      return []
    }
    var read = BoxReader(
      Array(bytes(box.body))
    )
    _ = try read.full()
    let count = try read.number(4)
    guard count <= Self.maxEntries else {
      throw Failure.damaged
    }
    let each = wide ? 1 : width / 4
    return try (0..<count).map { _ in
      try (0..<each).map { _ in
        try read.number(wide ? 8 : 4)
      }
    }
  }

  /// `range` of `source`, handed to `use`
  /// a part at a time.
  private func read(
    _ range: Range<Int>,
    from source: some ByteSource,
    use: ([UInt8]) -> Void
  ) throws {
    var spot = range.lowerBound
    while spot < range.upperBound {
      try Task.checkCancellation()
      let end = min(
        spot + Self.chunk,
        range.upperBound
      )
      use(try source.read(spot..<end))
      spot = end
    }
  }
}
