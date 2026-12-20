@testable import HoldTheEXIF
import XCTest

/// What a PNG's chunks say, and its clean
/// copy.
final class PNGInspectionTests: XCTestCase {
  private typealias Chunk = PNGFile.Chunk

  private let png = PNGMaker.png
  private let text = PNGMaker.text

  /// Every kind the sample carries, and a
  /// clean copy keeping the pixels, the
  /// pixel size and the orientation alone.
  func testCleansTheTaggedPNG() throws {
    let bytes = SamplePhoto.taggedPNG
    let before = try Opening.inspect(bytes)
      .get()
    XCTAssertEqual(before.kind, .png)
    XCTAssertEqual(
      before.findings.map(\.kind),
      [
        .location, .date, .camera, .lens,
        .identity, .software, .thumbnail,
        .otherExif, .xmp, .comment,
        .otherData, .trailer, .orientation,
      ]
    )
    XCTAssertEqual(
      before.parts.map(\.role),
      [
        .image, .image, .exif, .xmp,
        .comment, .comment, .comment,
        .comment, .otherApp, .otherApp,
        .image,
      ]
    )
    // Two texts aren't EXIF's kinds.
    let comments = before.findings.first {
      $0.kind == .comment
    }
    XCTAssertEqual(
      comments?.detail, .count(2)
    )
    let copy = Cleaner.bytes(of: before)
    let file = try PNGFile(bytes: copy)
    XCTAssertEqual(
      file.chunks.map(\.type),
      ["IHDR", "eXIf", "pHYs", "IDAT"]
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

  /// Without EXIF, text and time chunks
  /// say the date, software and names.
  func testReadsWhatTextsSay() throws {
    let file = try png([
      text(
        "tEXt",
        "Software",
        Array("Pen 2".utf8)
      ),
      text("zTXt", "Software", [0, 1]),
      text(
        "tEXt", "Author", Array("A".utf8)
      ),
      text("zTXt", "Source", [0, 1]),
      Chunk(
        type: "tIME",
        data: [0x07, 0xEA, 1, 16, 18, 5, 12]
      ),
    ])
    let found = Inspection(png: file)
      .findings
    XCTAssertEqual(found, [
      Finding(
        kind: .date,
        detail: .text(
          When.shown("2026:01:16 18:05:12")
        )
      ),
      Finding(
        kind: .camera, detail: .count(1)
      ),
      Finding(
        kind: .identity, detail: .count(1)
      ),
      Finding(
        kind: .software,
        detail: .text("Pen 2")
      ),
    ])
  }

  /// A color profile is kept as it is; a
  /// picture that isn't turned gets no
  /// EXIF.
  func testKeepsTheColorProfile() throws {
    let profile = Chunk(
      type: "iCCP",
      data: Array("Display\0\0".utf8)
        + [1, 2]
    )
    let file = try png([profile])
    let before = Inspection(png: file)
    XCTAssertEqual(
      before.findings,
      [
        Finding(
          kind: .colorProfile,
          detail: .count(1)
        ),
      ]
    )
    let clean = Cleaner.clean(file)
    XCTAssertEqual(clean, file)
    let after = Inspection(png: clean)
    XCTAssertEqual(
      Report(before: before, after: after)
        .kinds(.kept),
      [.colorProfile]
    )
  }

  /// Too many pixels to check quickly.
  func testRefusesAHugePicture() throws {
    let header = Chunk(
      type: "IHDR",
      data: [0, 1, 0, 0, 0, 1, 0, 0]
        + [8, 2, 0, 0, 0]
    )
    let plain = try PNGFile(
      bytes: SamplePhoto.plainPNG
    )
    let huge = PNGFile(
      chunks: [header, plain.chunks[1]]
    )
    XCTAssertEqual(
      Opening.inspect(huge.bytes),
      .failure(.tooLarge)
    )
  }

  /// ImageIO draws the sample and its
  /// copy, saved as Photo.png.
  func testDrawsAndSavesAPNG() throws {
    let checked = try Checked.of(
      SamplePhoto.taggedPNG
    )
    .get()
    XCTAssertEqual(
      checked.drawing.image.width, 48
    )
    XCTAssertEqual(
      checked.drawing.orientation, .right
    )
    XCTAssertEqual(
      Exports.fileName(SamplePhoto.plainPNG),
      "Photo.png"
    )
  }
}
