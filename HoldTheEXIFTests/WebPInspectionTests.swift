@testable import HoldTheEXIF
import XCTest

/// What a WebP's chunks say, and its clean
/// copy.
final class WebPInspectionTests: XCTestCase {
  private typealias Chunk = WebPFile.Chunk

  /// Every kind the sample carries, and a
  /// clean copy keeping the pixels and the
  /// orientation alone.
  func testCleansTheTaggedWebP() throws {
    let bytes = WebPMaker.tagged
    let before = try Opening.inspect(bytes)
      .get()
    XCTAssertEqual(before.kind, .webp)
    XCTAssertEqual(
      before.findings.map(\.kind),
      [
        .location, .date, .camera, .lens,
        .identity, .software, .thumbnail,
        .otherExif, .xmp, .otherData,
        .trailer, .orientation,
      ]
    )
    XCTAssertEqual(
      before.parts.map(\.role),
      [
        .image, .image, .exif, .xmp,
        .otherApp,
      ]
    )
    let copy = Cleaner.bytes(of: before)
    let file = try WebPFile(bytes: copy)
    XCTAssertEqual(
      file.chunks.map(\.type),
      ["VP8X", "VP8L", "EXIF"]
    )
    // The header says: EXIF, no XMP.
    XCTAssertEqual(
      file.chunks[0].data.first, 0x08
    )
    XCTAssertTrue(file.trailer.isEmpty)
    let after = try Opening.inspect(copy)
      .get()
    XCTAssertEqual(
      after.findings,
      [
        Finding(
          kind: .orientation,
          detail: .turned(6)
        ),
      ]
    )
    let report = Report(
      before: before, after: after
    )
    XCTAssertTrue(report.isClean)
  }

  /// A color profile is kept as it is; a
  /// picture that isn't turned gets no
  /// EXIF, and its header says so.
  func testKeepsTheColorProfile() {
    let profile = Chunk(
      type: "ICCP", data: [1, 2, 3, 4]
    )
    let pixels = WebPMaker.pixels
    let file = WebPFile(chunks: [
      // A profile and XMP.
      WebPMaker.header(0x24),
      profile,
      pixels,
      Chunk(
        type: "XMP ",
        data: SamplePhoto.xmpPacket
      ),
    ])
    let before = Inspection(webp: file)
    XCTAssertEqual(
      before.findings.map(\.kind),
      [.xmp, .colorProfile]
    )
    let clean = Cleaner.clean(file)
    XCTAssertEqual(
      clean,
      WebPFile(chunks: [
        WebPMaker.header(0x20), profile,
        pixels,
      ])
    )
    let report = Report(
      before: before,
      after: Inspection(webp: clean)
    )
    XCTAssertEqual(
      report.kinds(.kept), [.colorProfile]
    )
    XCTAssertEqual(
      report.kinds(.removed), [.xmp]
    )
    XCTAssertTrue(report.isClean)
  }

  /// EXIF that starts as a JPEG's does
  /// reads the same; a file with only its
  /// pixels is its own clean copy.
  func testReadsEXIFEitherWay() throws {
    let file = WebPFile(chunks: [
      WebPMaker.header(0x08),
      WebPMaker.pixels,
      Chunk(
        type: "EXIF", data: SamplePhoto.exif
      ),
    ])
    let found = Inspection(webp: file)
    XCTAssertEqual(found.turn, 6)
    XCTAssertTrue(found.has(.location))
    let plain = try WebPFile(
      bytes: WebPMaker.plain
    )
    XCTAssertEqual(
      Cleaner.clean(plain), plain
    )
    XCTAssertTrue(
      Inspection(webp: plain)
        .findings.isEmpty
    )
  }

  /// An animation's frame with another
  /// app's chunk inside, after its head.
  private func frame(
    _ extra: [Chunk]
  ) -> Chunk {
    let head = [UInt8](
      repeating: 0, count: 16
    )
    let inside = [WebPMaker.pixels] + extra
    return Chunk(
      type: "ANMF",
      data: head + inside.flatMap(\.bytes)
    )
  }

  /// What other apps put inside an
  /// animation's frames is found, and
  /// isn't in the copy.
  func testCleansInsideFrames() throws {
    let secret = Array("Private".utf8)
    let note = Chunk(
      type: "note", data: secret
    )
    let start = [
      // Animated.
      WebPMaker.header(0x02),
      Chunk(
        type: "ANIM",
        data: [0, 0, 0, 0, 0, 0]
      ),
    ]
    let file = WebPFile(
      chunks: start + [
        frame([note]), frame([note]),
      ]
    )
    let before = try Opening.inspect(
      file.bytes
    )
    .get()
    XCTAssertEqual(
      before.findings,
      [
        Finding(
          kind: .otherData, detail: .count(2)
        ),
      ]
    )
    let copy = Cleaner.bytes(of: before)
    XCTAssertEqual(
      try WebPFile(bytes: copy),
      WebPFile(
        chunks: start + [
          frame([]), frame([]),
        ]
      )
    )
    XCTAssertNil(
      copy.firstRange(of: secret)
    )
    let after = try Opening.inspect(copy)
      .get()
    XCTAssertTrue(after.findings.isEmpty)
    XCTAssertTrue(
      Report(before: before, after: after)
        .isClean
    )
  }

  /// A frame that's cut short, has no
  /// pixels, or whose chunks can't be
  /// read: nothing the app can clean.
  func testNeedsFramesItCanRead() {
    let pixels = WebPMaker.pixels
    let head = [UInt8](
      repeating: 0, count: 16
    )
    let frames = [
      Chunk(type: "ANMF", data: [0, 0]),
      Chunk(type: "ANMF", data: head),
      Chunk(
        type: "ANMF",
        data: head + pixels.bytes + [1, 2, 3]
      ),
    ]
    for bad in frames {
      let file = WebPFile(chunks: [
        WebPMaker.header(0x02),
        frame([]),
        bad,
      ])
      XCTAssertFalse(file.hasPicture)
      XCTAssertEqual(
        Opening.inspect(file.bytes),
        .failure(.damaged)
      )
    }
  }

  /// Too many pixels to check quickly.
  func testRefusesAHugePicture() {
    let header = Chunk(
      type: "VP8X",
      data: [0, 0, 0, 0, 0xFF, 0xFF, 0]
        + [0xFF, 0xFF, 0]
    )
    let huge = WebPFile(
      chunks: [header, WebPMaker.pixels]
    )
    XCTAssertEqual(
      Opening.inspect(huge.bytes),
      .failure(.tooLarge)
    )
  }

  /// ImageIO draws the sample and its
  /// copy, saved as Photo.webp.
  func testDrawsAndSavesAWebP() throws {
    let checked = try Checked.of(
      WebPMaker.tagged
    )
    .get()
    XCTAssertEqual(
      checked.drawing.image.width, 48
    )
    XCTAssertEqual(
      checked.drawing.orientation, .right
    )
    let copy = Cleaner.bytes(
      of: checked.inspection
    )
    let drawn = try Checked.of(copy).get()
    XCTAssertEqual(
      drawn.drawing.image.height, 32
    )
    XCTAssertEqual(
      Exports.fileName(WebPMaker.plain),
      "Photo.webp"
    )
  }
}
