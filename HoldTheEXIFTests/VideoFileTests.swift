@testable import HoldTheEXIF
import XCTest

/// Reading a video's structure and what it
/// carries.
final class VideoFileTests: XCTestCase {
  private typealias Maker = VideoMaker

  private let url = URL(
    filePath: "/tmp/IMG_0044.MOV"
  )

  /// The video `bytes` hold, inspected.
  private func inspect(
    _ bytes: [UInt8]
  ) throws -> Inspection {
    try Opening.opened(
      Memory(bytes: bytes), at: url
    )
  }

  func testReadsTheTaggedVideo() throws {
    let photo = try inspect(
      SamplePhoto.taggedVideo
    )
    XCTAssertEqual(photo.kind, .video)
    let file = try XCTUnwrap(photo.video)
    XCTAssertTrue(file.isQuickTime)
    XCTAssertEqual(file.format, "MOV")
    XCTAssertEqual(file.turn, 6)
    XCTAssertEqual(photo.turn, 6)
    XCTAssertEqual(
      file.dimensions?.width, 1920
    )
    XCTAssertEqual(
      file.dimensions?.height, 1080
    )
    XCTAssertEqual(file.duration, 5)
    XCTAssertEqual(
      photo.parts.map(\.name),
      [
        "ftyp", "mdat", "mvhd", "trak",
        "trak", "udta", "meta", "uuid",
      ]
    )
    XCTAssertEqual(
      photo.parts.map(\.role),
      [
        .structure, .media, .structure,
        .structure, .timed, .otherApp,
        .otherApp, .otherApp,
      ]
    )
    let track = file.mediaTracks[0]
    XCTAssertEqual(
      try file.samples(of: track),
      [28..<128]
    )
  }

  func testReadsThePlainVideo() throws {
    let photo = try inspect(
      SamplePhoto.plainVideo
    )
    XCTAssertEqual(photo.findings, [])
    XCTAssertEqual(photo.turn, 1)
    XCTAssertNil(Inspection(
      file: try JPEGFile(
        bytes: SamplePhoto.plain
      )
    ).video)
  }

  /// A movie of a bare track: no handler,
  /// table or headers to read.
  func testReadsABareMovie() throws {
    let bytes = Maker.file(
      media: [],
      movie: BoxWriter.full("mvhd", [])
        + BoxWriter.box("trak", [])
    )
    let photo = try inspect(bytes)
    let file = try XCTUnwrap(photo.video)
    XCTAssertFalse(file.isQuickTime)
    XCTAssertEqual(file.format, "MP4")
    XCTAssertEqual(file.turn, 1)
    XCTAssertNil(file.dimensions)
    XCTAssertEqual(file.duration, 0)
    XCTAssertEqual(file.times, [])
    XCTAssertEqual(
      file.mediaTracks.count, 1
    )
    XCTAssertEqual(
      try file.samples(
        of: file.mediaTracks[0]
      ),
      []
    )
    XCTAssertEqual(photo.findings, [])
  }

  /// Boxes may give their size in 8 bytes,
  /// or run to the end (size 0).
  func testReadsEveryBoxSize() throws {
    let wide = BoxWriter.number(1, 4)
      + BoxWriter.code("free")
      + BoxWriter.number(16, 8)
    let last = BoxWriter.number(0, 4)
      + BoxWriter.code("free")
      + Maker.zeros(4)
    let file = try VideoFile(Memory(
      bytes: SamplePhoto.plainVideo
        + wide + last
    ))
    XCTAssertEqual(
      file.boxes.suffix(2).map(\.size),
      [16, 12]
    )
    XCTAssertEqual(
      file.boxes.suffix(2).map(\.head),
      [16, 8]
    )
  }

  func testRefusesDamagedVideos() {
    let plain = SamplePhoto.plainVideo
    let moov = BoxWriter.box("moov", [])
    let damaged: [[UInt8]] = [
      // No file type first.
      Array(plain.dropFirst(20)),
      // No movie box, or two.
      Array(plain.prefix(20)),
      plain + moov,
      // In fragments.
      plain + BoxWriter.box("moof", []),
      // A box smaller than its header.
      plain + BoxWriter.number(4, 4)
        + BoxWriter.code("free"),
      // Bigger than the file.
      plain + BoxWriter.number(99, 4)
        + BoxWriter.code("free"),
      // Cut short in its header.
      plain + [0, 0],
    ]
    for bytes in damaged {
      XCTAssertEqual(
        Opening.video(
          Memory(bytes: bytes), at: url
        ),
        .failure(.damagedVideo)
      )
    }
  }

  /// Too many boxes, at the top or in the
  /// movie box, aren't read.
  func testRefusesEndlessBoxes() {
    let free = Array(
      repeating: BoxWriter.box("free", []),
      count: 100_001
    ).flatMap(\.self)
    let top = SamplePhoto.plainVideo + free
    let inside = Maker.file(
      media: [],
      movie: free
    )
    for bytes in [top, inside] {
      XCTAssertThrowsError(
        try VideoFile(Memory(bytes: bytes))
      )
    }
  }

  func testRefusesHugeVideos() {
    let type = BoxWriter.box(
      "ftyp", BoxWriter.code("isom")
    )
    let movie = BoxWriter.number(
      Opening.limit + 8, 4
    ) + BoxWriter.code("moov")
    let big = Huge(
      head: type + movie,
      size: 12 + Opening.limit + 8
    )
    XCTAssertEqual(
      Opening.video(big, at: url),
      .failure(.damagedVideo)
    )
    let huge = Huge(
      head: [],
      size: Opening.videoLimit + 1
    )
    XCTAssertEqual(
      Opening.video(huge, at: url),
      .failure(.videoTooLarge)
    )
  }
}
