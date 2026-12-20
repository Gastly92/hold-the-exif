@testable import HoldTheEXIF
import XCTest

/// Finding a video's samples from its
/// sample tables.
final class VideoMediaTests: XCTestCase {
  private typealias Maker = VideoMaker

  /// Where the samples of a movie whose
  /// one track's table holds `table` are,
  /// with 30 bytes of samples.
  private func samples(
    _ table: [UInt8]
  ) throws -> [Range<Int>] {
    let bytes = Maker.file(
      media: Maker.zeros(30),
      movie: Maker.track(table)
    )
    let file = try VideoFile(
      Memory(bytes: bytes)
    )
    return try file.samples(
      of: file.mediaTracks[0]
    )
  }

  /// 64-bit chunk offsets, one size for
  /// all samples, and chunks holding
  /// different numbers of samples.
  func testReadsEveryTable() throws {
    let start = Maker.mediaAt
    let chunks = Maker.table(
      "co64",
      [[start], [start + 6]],
      width: 8
    )
    let runs = Maker.table(
      "stsc", [[1, 1, 1], [2, 2, 1]]
    )
    let found = try samples(
      chunks + runs
        + Maker.sizes(each: 6, count: 3)
    )
    XCTAssertEqual(
      found,
      [
        start..<start + 6,
        start + 6..<start + 18,
      ]
    )
    // No sizes: empty chunks.
    let empty = try samples(
      Maker.table("stco", [[start]])
    )
    XCTAssertEqual(empty, [start..<start])
  }

  func testRefusesDamagedTables() {
    let start = Maker.mediaAt
    let chunk = Maker.table(
      "stco", [[start]]
    )
    let five = Maker.table(
      "stsc", [[1, 5, 1]]
    )
    let tables: [[UInt8]] = [
      // More samples than sizes.
      chunk + five
        + Maker.sizes(each: 2, count: 3),
      // Past the end of the file.
      Maker.table("stco", [[999]]) + five
        + Maker.sizes(each: 2, count: 5),
      // Too many sizes or chunks.
      Maker.sizes(
        each: 0, count: 20_000_001
      ),
      BoxWriter.full(
        "stco",
        BoxWriter.number(20_000_001, 4)
      ),
      // Fewer chunks than it says.
      BoxWriter.full(
        "stco",
        BoxWriter.number(2, 4)
          + BoxWriter.number(start, 4)
      ),
    ]
    for table in tables {
      XCTAssertThrowsError(
        try samples(table)
      )
    }
  }

  /// The movie's dimensions and turn come
  /// from a version 1 track header too.
  func testReadsLongHeaders() throws {
    let one = 0x10000
    let matrix = [
      0, one, 0, 0xFFFF_0000, 0, 0,
      0, 0, 0x4000_0000,
    ].flatMap { BoxWriter.number($0, 4) }
    let head = BoxWriter.full(
      "tkhd",
      version: 1,
      flags: 3,
      // Times, then the track's number,
      // length, layer and volume.
      Maker.zeros(16) + Maker.zeros(32)
        + matrix
        + BoxWriter.number(640 << 16, 4)
        + BoxWriter.number(480 << 16, 4)
    )
    let handler = BoxWriter.full(
      "hdlr",
      Maker.zeros(4) + BoxWriter.code("vide")
        + Maker.zeros(12)
    )
    let track = BoxWriter.box(
      "trak",
      head + BoxWriter.box("mdia", handler)
    )
    let file = try VideoFile(Memory(
      bytes: Maker.file(
        media: [],
        movie: track
      )
    ))
    XCTAssertEqual(file.turn, 6)
    XCTAssertEqual(
      file.dimensions?.width, 640
    )
    XCTAssertEqual(file.times.count, 1)
    XCTAssertEqual(file.times[0].count, 16)
  }
}
