import Foundation
@testable import HoldTheEXIF

/// Made-up MP4 movies for tests: a file
/// type box (16 bytes), a media box whose
/// contents start at 24, and a movie box.
enum VideoMaker {
  /// Where the media box's contents start.
  static let mediaAt = 24

  /// A movie: `media` bytes of samples,
  /// then a movie box holding `movie`.
  static func file(
    media: [UInt8],
    movie: [UInt8]
  ) -> [UInt8] {
    let type = BoxWriter.box(
      "ftyp",
      BoxWriter.code("isom")
        + BoxWriter.number(0, 4)
    )
    return type
      + BoxWriter.box("mdat", media)
      + BoxWriter.box("moov", movie)
  }

  /// A sound track whose sample table
  /// holds `table`, its media box also
  /// holding `extra`.
  static func track(
    _ table: [UInt8],
    extra: [UInt8] = []
  ) -> [UInt8] {
    let handler = BoxWriter.full(
      "hdlr",
      zeros(4) + BoxWriter.code("soun")
        + zeros(12)
    )
    let info = BoxWriter.box(
      "minf", BoxWriter.box("stbl", table)
    )
    return BoxWriter.box(
      "trak",
      BoxWriter.box(
        "mdia", handler + info + extra
      )
    )
  }

  /// A table box of `type`: a count of
  /// `rows`, then each row's numbers,
  /// `width` bytes each.
  static func table(
    _ type: String,
    _ rows: [[Int]],
    width: Int = 4
  ) -> [UInt8] {
    let numbers = rows.flatMap { row in
      row.flatMap {
        BoxWriter.number($0, width)
      }
    }
    return BoxWriter.full(
      type,
      BoxWriter.number(rows.count, 4)
        + numbers
    )
  }

  /// A sample size box: one size for all
  /// `count` samples, or (size 0) `sizes`.
  static func sizes(
    each: Int,
    count: Int,
    _ sizes: [Int] = []
  ) -> [UInt8] {
    BoxWriter.full(
      "stsz",
      BoxWriter.number(each, 4)
        + BoxWriter.number(count, 4)
        + sizes.flatMap {
          BoxWriter.number($0, 4)
        }
    )
  }

  /// `count` zero bytes.
  static func zeros(
    _ count: Int
  ) -> [UInt8] {
    Array(repeating: 0, count: count)
  }
}

/// Bytes in memory, read as a video file.
struct Memory: ByteSource {
  let bytes: [UInt8]

  var size: Int {
    bytes.count
  }

  func read(
    _ range: Range<Int>
  ) throws -> [UInt8] {
    guard range.lowerBound >= 0,
      range.upperBound <= bytes.count
    else { throw VideoFile.Failure.damaged }
    return Array(bytes[range])
  }
}

/// A file far bigger than memory holds:
/// `head` at its start, zeros after.
struct Huge: ByteSource {
  let head: [UInt8]
  let size: Int

  func read(
    _ range: Range<Int>
  ) -> [UInt8] {
    range.map {
      $0 < head.count ? head[$0] : 0
    }
  }
}

extension Array where Element == UInt8 {
  /// These bytes with `patches` written.
  func patched(
    _ patches: [Patch]
  ) -> Self {
    var all = self
    for patch in patches {
      let new = patch.bytes ?? Self(
        repeating: 0, count: patch.count
      )
      let end = patch.start + new.count
      all.replaceSubrange(
        patch.start..<end, with: new
      )
    }
    return all
  }
}

extension Opening {
  /// The video `source` reads, saved at
  /// `url`, inspected; throws its problem.
  static func opened(
    _ source: some ByteSource,
    at url: URL
  ) throws -> Inspection {
    try video(source, at: url).get()
  }
}
