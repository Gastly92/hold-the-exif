@testable import HoldTheEXIF
import XCTest

/// Reading EXIF and TIFF data.
final class ExifTests: XCTestCase {
  /// The sample's EXIF segment.
  private func sampleExif() throws -> Exif {
    let file = try JPEGFile(
      bytes: SamplePhoto.tagged
    )
    let segment = try XCTUnwrap(
      file.segments.first {
        $0.starts(with: Exif.prefix)
      }
    )
    return try XCTUnwrap(
      Exif(payload: segment.payload)
    )
  }

  func testReadsEveryDirectory() throws {
    let exif = try sampleExif()
    XCTAssertEqual(
      exif.field(0x010F, in: .main)?.text,
      "Northwind"
    )
    XCTAssertEqual(
      exif.field(0xA434, in: .capture)?.text,
      "24-70mm f/2.8"
    )
    XCTAssertEqual(
      exif.field(0x8827, in: .capture)?
        .number,
      100
    )
    XCTAssertEqual(
      exif.field(0x0202, in: .thumbnail)?
        .number,
      UInt32(SamplePhoto.plain.count)
    )
    XCTAssertNil(
      exif.field(0x8769, in: .main)
    )
    XCTAssertEqual(exif.orientation, 6)
  }

  func testReadsTheLocation() throws {
    let place = try XCTUnwrap(
      try sampleExif().location
    )
    XCTAssertEqual(
      place.latitude, 48.8567, accuracy: 1e-4
    )
    XCTAssertEqual(
      place.longitude, 2.3508, accuracy: 1e-4
    )
  }

  func testSouthAndWestAreNegative() throws {
    let gps = TIFFDirectory(fields: [
      (1, .text("S")),
      (2, .fractions([10, 1, 30, 1, 0, 1])),
      (3, .text("W")),
      (4, .fractions([20, 1, 0, 1, 0, 0])),
    ])
    let exif = try XCTUnwrap(
      Exif(payload: payload([
        (0x8825, .directory(gps)),
      ]))
    )
    let place = try XCTUnwrap(exif.location)
    XCTAssertEqual(place.latitude, -10.5)
    XCTAssertEqual(place.longitude, -20)
  }

  func testShowsValues() throws {
    let exif = try sampleExif()
    func shown(
      _ tag: UInt16,
      _ place: Exif.Place
    ) -> String? {
      exif.field(tag, in: place)?.shown
    }
    XCTAssertEqual(
      shown(0x0110, .main), "NW-7"
    )
    XCTAssertEqual(shown(0x0112, .main), "6")
    XCTAssertEqual(
      shown(0x829A, .capture), "1/250"
    )
    XCTAssertEqual(
      exif.field(0x0110, in: .main)?.size, 0
    )
  }

  func testOrientationOnly() throws {
    let exif = try XCTUnwrap(
      Exif(
        payload: Exif.payload(orientation: 8)
      )
    )
    XCTAssertEqual(exif.orientation, 8)
    XCTAssertEqual(exif.entries.count, 1)
    XCTAssertNil(exif.location)
  }

  func testUprightUnlessValid() throws {
    let none = try XCTUnwrap(
      Exif(payload: payload([]))
    )
    XCTAssertEqual(none.orientation, 1)
    let wrong = try XCTUnwrap(
      Exif(payload: payload([
        (0x0112, .short(9)),
      ]))
    )
    XCTAssertEqual(wrong.orientation, 1)
  }

  func testRejectsOtherPayloads() {
    XCTAssertNil(Exif(payload: []))
    XCTAssertNil(
      Exif(payload: Exif.prefix + [1, 2, 3])
    )
    let bad = Exif.prefix
      + [0x4D, 0x4D, 0, 43, 0, 0, 0, 8]
    XCTAssertNil(Exif(payload: bad))
    let odd = Exif.prefix
      + [0x41, 0x41, 0, 42, 0, 0, 0, 8]
    XCTAssertNil(Exif(payload: odd))
  }

  /// Little-endian TIFF, as many cameras
  /// write it.
  func testReadsLittleEndian() throws {
    let tiff: [UInt8] = [
      0x49, 0x49, 42, 0, 8, 0, 0, 0,
      // One field: orientation 3.
      1, 0,
      0x12, 0x01, 3, 0, 1, 0, 0, 0,
      3, 0, 0, 0,
      0, 0, 0, 0,
    ]
    let exif = try XCTUnwrap(
      Exif(payload: Exif.prefix + tiff)
    )
    XCTAssertEqual(exif.orientation, 3)
  }

  /// Offsets past the end, and directories
  /// that point back at themselves, read as
  /// nothing rather than crashing.
  func testSurvivesBadOffsets() throws {
    let tiff: [UInt8] = [
      0x4D, 0x4D, 0, 42, 0, 0, 0, 8,
      0, 2,
      // EXIF directory: this one again.
      0x87, 0x69, 0, 4, 0, 0, 0, 1,
      0, 0, 0, 8,
      // Text past the end.
      0x01, 0x0F, 0, 2, 0, 0, 0, 9,
      0, 0, 1, 0,
      // Next directory: this one again.
      0, 0, 0, 8,
    ]
    let exif = try XCTUnwrap(
      Exif(payload: Exif.prefix + tiff)
    )
    XCTAssertTrue(exif.entries.isEmpty)
    let reader = try XCTUnwrap(
      TIFFReader(bytes: tiff)
    )
    XCTAssertNil(
      reader.slice(at: -1, count: 1)
    )
    XCTAssertTrue(
      reader.directory(at: 2).fields.isEmpty
    )
  }

  func testReadsOtherTypes() throws {
    let tiff: [UInt8] = [
      0x4D, 0x4D, 0, 42, 0, 0, 0, 8,
      0, 1,
      // UNDEFINED, 2 bytes.
      0x90, 0x00, 0, 7, 0, 0, 0, 2,
      0x30, 0x32,
      0, 0,
      0, 0, 0, 0,
    ]
    let reader = try XCTUnwrap(
      TIFFReader(bytes: tiff)
    )
    let field = try XCTUnwrap(
      reader.directory(at: 8).fields.first
    )
    XCTAssertEqual(
      field.value, .bytes([48, 50])
    )
    XCTAssertNil(field.shown)
    XCTAssertEqual(field.size, 2)
    XCTAssertNil(field.text)
    XCTAssertNil(field.number)
    XCTAssertTrue(field.decimals.isEmpty)
  }

  /// An EXIF payload with `fields` in IFD0.
  private func payload(
    _ fields: [(UInt16, TIFFEntry)]
  ) -> [UInt8] {
    let dir = TIFFDirectory(
      fields: fields.map { ($0.0, $0.1) }
    )
    return Exif.prefix
      + TIFFWriter.bytes(dir)
  }
}
