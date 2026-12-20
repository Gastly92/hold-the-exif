@testable import HoldTheEXIF
import XCTest

/// Reading and writing PNG chunks, and
/// what a PNG's chunks say.
final class PNGFileTests: XCTestCase {
  private typealias Chunk = PNGFile.Chunk

  private let png = PNGMaker.png
  private let text = PNGMaker.text

  func testReadsAndWritesChunks() throws {
    let bytes = SamplePhoto.plainPNG
    let file = try PNGFile(bytes: bytes)
    XCTAssertEqual(
      file.chunks.map(\.type),
      ["IHDR", "IDAT"]
    )
    XCTAssertTrue(file.hasPicture)
    XCTAssertEqual(file.pixels, 48 * 32)
    XCTAssertEqual(file.bytes, bytes)
    // The checksum PNG's spec gives for
    // an empty end chunk.
    XCTAssertEqual(
      Chunk.crc(Array("IEND".utf8)),
      0xAE42_6082
    )
    let tagged = try PNGFile(
      bytes: SamplePhoto.taggedPNG
    )
    XCTAssertEqual(
      tagged.trailer, Array("More data".utf8)
    )
  }

  func testRefusesWhatIsntAPNG() {
    let plain = SamplePhoto.plainPNG
    func failure(
      _ bytes: [UInt8]
    ) -> PNGFile.Failure? {
      do {
        _ = try PNGFile(bytes: bytes)
        return nil
      } catch {
        return error as? PNGFile.Failure
      }
    }
    XCTAssertEqual(
      failure(SamplePhoto.plain), .notPNG
    )
    // Cut short, before its end.
    XCTAssertEqual(
      failure(Array(plain.dropLast(12))),
      .damaged
    )
    // A chunk type that isn't letters.
    var bad = plain
    bad[12] = 0x31
    XCTAssertEqual(failure(bad), .damaged)
    // A length past the end.
    var long = plain
    long[8] = 0x7F
    XCTAssertEqual(failure(long), .damaged)
    // A changed width, or checksum.
    var wider = plain
    wider[19] ^= 1
    XCTAssertEqual(failure(wider), .damaged)
    var sum = plain
    sum[32] ^= 1
    XCTAssertEqual(failure(sum), .damaged)
    // An end that isn't empty.
    let file = try? PNGFile(bytes: plain)
    let end = Chunk(type: "IEND", data: [0])
    let full = PNGFile.signature
      + (file?.chunks ?? []).flatMap(\.bytes)
      + end.bytes
    XCTAssertEqual(failure(full), .damaged)
  }

  /// A width or height of 0, or past what
  /// PNG allows: nothing to show.
  func testNeedsSidesPNGAllows() throws {
    let plain = try PNGFile(
      bytes: SamplePhoto.plainPNG
    )
    let sides: [[UInt8]] = [
      [0, 0, 0, 0, 0, 0, 0, 32],
      [0, 0, 0, 48, 0, 0, 0, 0],
      [0x80, 0, 0, 0, 0, 0, 0, 32],
      [0xFF, 0xFF, 0xFF, 0xFF]
        + [0xFF, 0xFF, 0xFF, 0xFF],
    ]
    for side in sides {
      let header = Chunk(
        type: "IHDR",
        data: side + [8, 2, 0, 0, 0]
      )
      let file = PNGFile(
        chunks: [header, plain.chunks[1]]
      )
      XCTAssertFalse(file.hasPicture)
      XCTAssertEqual(file.pixels, 0)
      XCTAssertEqual(
        Opening.inspect(file.bytes),
        .failure(.damaged)
      )
    }
  }

  /// No header first, no pixels, or a
  /// critical chunk the app doesn't know:
  /// nothing to show.
  func testNeedsAPictureItKnows() throws {
    let plain = try PNGFile(
      bytes: SamplePhoto.plainPNG
    )
    let header = plain.chunks[0]
    let pixels = plain.chunks[1]
    let none = PNGFile(chunks: [pixels])
    XCTAssertFalse(none.hasPicture)
    XCTAssertEqual(none.pixels, 0)
    XCTAssertFalse(
      PNGFile(chunks: [header]).hasPicture
    )
    let odd = Chunk(type: "ABCD", data: [])
    let unknown = try png([odd])
    XCTAssertTrue(odd.isCritical)
    XCTAssertFalse(unknown.hasPicture)
    XCTAssertEqual(
      Opening.inspect(unknown.bytes),
      .failure(.damaged)
    )
  }

  func testReadsTexts() {
    let plain = text(
      "tEXt", "Software", Array("Pen".utf8)
    )
    XCTAssertEqual(plain.keyword, "Software")
    XCTAssertEqual(plain.text, "Pen")
    let words = Array("en\0Titel\0Été".utf8)
    let open = text(
      "iTXt", "Title", [0, 0] + words
    )
    XCTAssertEqual(open.text, "Été")
    let packed = text(
      "iTXt", "Title", [1, 0, 0, 0, 9]
    )
    XCTAssertNil(packed.text)
    let short = text("iTXt", "Title", [0, 0])
    XCTAssertNil(short.text)
    let zipped = text(
      "zTXt", "Title", [0, 1]
    )
    XCTAssertEqual(zipped.keyword, "Title")
    XCTAssertNil(zipped.text)
    let other = Chunk(type: "pHYs", data: [])
    XCTAssertNil(other.keyword)
    XCTAssertNil(other.text)
    let time = Chunk(
      type: "tIME",
      data: [0x07, 0xEA, 1, 16, 18, 5, 12]
    )
    XCTAssertEqual(
      time.time, "2026:01:16 18:05:12"
    )
    let cut = Chunk(type: "tIME", data: [7])
    XCTAssertNil(cut.time)
  }
}
