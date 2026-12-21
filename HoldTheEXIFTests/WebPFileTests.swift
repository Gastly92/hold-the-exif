@testable import HoldTheEXIF
import XCTest

/// Reading and writing WebP chunks, and
/// what a WebP's first chunk says.
final class WebPFileTests: XCTestCase {
  private typealias Chunk = WebPFile.Chunk

  private let plain = WebPMaker.plain

  /// Why `bytes` can't be read, if so.
  private func failure(
    _ bytes: [UInt8]
  ) -> WebPFile.Failure? {
    do {
      _ = try WebPFile(bytes: bytes)
      return nil
    } catch {
      return error as? WebPFile.Failure
    }
  }

  func testReadsAndWritesChunks() throws {
    let file = try WebPFile(bytes: plain)
    XCTAssertEqual(
      file.chunks.map(\.type), ["VP8L"]
    )
    XCTAssertTrue(file.hasPicture)
    XCTAssertEqual(file.pixels, 48 * 32)
    XCTAssertEqual(file.bytes, plain)
    let bytes = WebPMaker.tagged
    let tagged = try WebPFile(bytes: bytes)
    XCTAssertEqual(
      tagged.chunks.map(\.type),
      [
        "VP8X", "VP8L", "EXIF", "XMP ",
        "note",
      ]
    )
    XCTAssertEqual(
      tagged.trailer, Array("More data".utf8)
    )
    XCTAssertTrue(tagged.hasPicture)
    XCTAssertEqual(tagged.pixels, 48 * 32)
    XCTAssertEqual(tagged.bytes, bytes)
  }

  /// A chunk of an odd size is padded; a
  /// last one that isn't still reads.
  func testPadsOddChunks() throws {
    let odd = Chunk(type: "note", data: [7])
    let file = WebPFile(chunks: [
      WebPMaker.header(0), WebPMaker.pixels,
      odd,
    ])
    let bytes = file.bytes
    XCTAssertEqual(bytes.count % 2, 0)
    XCTAssertEqual(
      try WebPFile(bytes: bytes), file
    )
    var short = Array(bytes.dropLast())
    short[4] -= 1
    XCTAssertEqual(
      try WebPFile(bytes: short), file
    )
  }

  func testRefusesWhatIsntAWebP() {
    XCTAssertEqual(
      failure(SamplePhoto.plain), .notWebP
    )
    // A size past the end, or too small
    // to hold anything.
    var long = plain
    long[4] = 0xFF
    XCTAssertEqual(failure(long), .damaged)
    var none = plain
    none[4] = 0
    XCTAssertEqual(failure(none), .damaged)
    // A chunk cut short in its header, or
    // in its data.
    let head = Array("RIFF".utf8)
      + [8, 0, 0, 0] + Array("WEBPVP8L".utf8)
    XCTAssertEqual(failure(head), .damaged)
    var cut = plain
    cut[16] = 0xFF
    XCTAssertEqual(failure(cut), .damaged)
    // A type that isn't text.
    var bad = plain
    bad[12] = 1
    XCTAssertEqual(failure(bad), .damaged)
  }

  /// A lossy picture says its size after
  /// a start code.
  func testReadsALossySize() {
    let start: [UInt8] = [
      0, 0, 0, 0x9D, 0x01, 0x2A,
    ]
    let lossy = WebPFile(chunks: [
      Chunk(
        type: "VP8 ",
        data: start + [48, 0, 32, 0]
      ),
    ])
    XCTAssertTrue(lossy.hasPicture)
    XCTAssertEqual(lossy.pixels, 48 * 32)
    let flat = WebPFile(chunks: [
      Chunk(
        type: "VP8 ",
        data: start + [0, 0, 32, 0]
      ),
    ])
    XCTAssertFalse(flat.hasPicture)
    XCTAssertEqual(flat.pixels, 0)
  }

  /// No chunks, a first chunk that says
  /// no size, no pixels, or more than
  /// pixels without an extended header:
  /// nothing to show.
  func testNeedsAPictureItKnows() {
    let pixels = WebPMaker.pixels
    let header = WebPMaker.header(0)
    let empty = WebPFile(chunks: [])
    let files = [
      empty,
      WebPFile(chunks: [
        Chunk(type: "VP8L", data: [0, 0]),
      ]),
      WebPFile(chunks: [
        Chunk(type: "VP8X", data: [0]),
        pixels,
      ]),
      WebPFile(chunks: [header]),
      WebPFile(chunks: [
        pixels,
        Chunk(type: "EXIF", data: []),
      ]),
    ]
    for file in files {
      XCTAssertFalse(file.hasPicture)
      XCTAssertEqual(
        Opening.inspect(file.bytes),
        .failure(.damaged)
      )
    }
    XCTAssertEqual(empty.pixels, 0)
    XCTAssertEqual(
      try WebPFile(bytes: empty.bytes), empty
    )
  }
}
