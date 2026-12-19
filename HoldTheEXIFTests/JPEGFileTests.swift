@testable import HoldTheEXIF
import XCTest

/// Reading and writing JPEG segments.
final class JPEGFileTests: XCTestCase {
  func testRoundTripsTheSample() throws {
    let bytes = SamplePhoto.tagged
    let file = try JPEGFile(bytes: bytes)
    XCTAssertEqual(file.bytes, bytes)
    XCTAssertEqual(
      file.trailer, SamplePhoto.plain
    )
    let markers = file.segments.map(\.marker)
    XCTAssertEqual(markers.first, 0xE0)
    XCTAssertEqual(markers.last, 0xDA)
  }

  func testRejectsOtherBytes() {
    XCTAssertThrowsError(
      try JPEGFile(bytes: SamplePhoto.heic)
    ) {
      XCTAssertEqual(
        $0 as? JPEGFile.Failure, .notJPEG
      )
    }
  }

  func testRejectsDamagedFiles() {
    let cases: [[UInt8]] = [
      // Cut short in the pixels.
      SamplePhoto.damaged,
      // Only start of image.
      [0xFF, 0xD8],
      // A marker with no length.
      [0xFF, 0xD8, 0xFF, 0xE1, 0x00],
      // A length past the end.
      [
        0xFF, 0xD8, 0xFF, 0xE1, 0x00, 0x09, 1
      ],
      // A length under two.
      [0xFF, 0xD8, 0xFF, 0xE1, 0x00, 0x01],
      // Junk where a marker belongs.
      [0xFF, 0xD8, 0x12],
      // Padding and nothing after it.
      [0xFF, 0xD8, 0xFF, 0xFF],
      // A scan with no end of image.
      [
        0xFF,
        0xD8,
        0xFF,
        0xDA,
        0,
        3,
        1,
        0x12,
        0x34,
      ],
    ]
    for bytes in cases {
      XCTAssertThrowsError(
        try JPEGFile(bytes: bytes)
      ) {
        XCTAssertEqual(
          $0 as? JPEGFile.Failure, .damaged
        )
      }
    }
  }

  /// Stuffed bytes and restart markers stay
  /// in the scan; padding before a marker
  /// and lone markers are read.
  func testReadsScanDetails() throws {
    let scan: [UInt8] = [
      0x12, 0xFF, 0x00, 0x34, 0xFF, 0xD0,
      0x56,
    ]
    let bytes: [UInt8] = [0xFF, 0xD8]
      + [0xFF, 0xDA, 0x00, 0x03, 0x01]
      + scan
      + [0xFF, 0xFF, 0xD0]
      + [0xFF, 0xD9, 0xAB]
    let file = try JPEGFile(bytes: bytes)
    XCTAssertEqual(file.segments.count, 2)
    XCTAssertEqual(
      file.segments[0].scan, scan
    )
    XCTAssertEqual(
      file.segments[1].marker, 0xD0
    )
    XCTAssertEqual(file.trailer, [0xAB])
    // Padding isn't kept.
    XCTAssertEqual(
      file.bytes,
      [
        0xFF,
        0xD8,
        0xFF,
        0xDA,
        0x00,
        0x03,
        0x01,
      ]
        + scan + [
          0xFF, 0xD0, 0xFF, 0xD9, 0xAB
        ]
    )
  }

  func testSortsSegments() {
    let app = JPEGFile.Segment(marker: 0xE1)
    let note = JPEGFile.Segment(marker: 0xFE)
    let table = JPEGFile.Segment(
      marker: 0xDB
    )
    XCTAssertTrue(app.isApp)
    XCTAssertFalse(app.isImage)
    XCTAssertTrue(note.isComment)
    XCTAssertFalse(note.isImage)
    XCTAssertTrue(table.isImage)
  }

  func testImageBytesLeaveOutMetadata()
    throws {
    let tagged = try JPEGFile(
      bytes: SamplePhoto.tagged
    )
    let plain = try JPEGFile(
      bytes: SamplePhoto.plain
    )
    XCTAssertEqual(
      tagged.imageBytes, plain.imageBytes
    )
    XCTAssertNotEqual(
      tagged.bytes, plain.bytes
    )
  }
}
