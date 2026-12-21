@testable import HoldTheEXIF
import XCTest

/// Sorting what a photo carries into kinds.
final class InspectionTests: XCTestCase {
  private func inspect(
    _ bytes: [UInt8]
  ) throws -> Inspection {
    try Opening.inspect(bytes).get()
  }

  func testFindsEverythingInTheSample()
    throws {
    let photo = try inspect(
      SamplePhoto.tagged
    )
    let kinds = photo.findings.map(\.kind)
    XCTAssertEqual(kinds, [
      .location, .date, .camera, .lens,
      .identity, .software, .thumbnail,
      .otherExif, .xmp, .iptc, .comment,
      .trailer, .orientation,
    ])
    func detail(_ kind: Kind) -> Detail? {
      photo.findings.first {
        $0.kind == kind
      }?.detail
    }
    XCTAssertEqual(
      detail(.date),
      .text(
        When.shown("2026:01:15 09:41:00")
      )
    )
    XCTAssertEqual(
      detail(.camera),
      .text("Northwind NW-7")
    )
    XCTAssertEqual(
      detail(.lens),
      .text("Northwind 24-70mm f/2.8")
    )
    XCTAssertEqual(
      detail(.identity), .count(2)
    )
    XCTAssertEqual(
      detail(.otherExif), .count(4)
    )
    XCTAssertEqual(
      detail(.orientation), .turned(6)
    )
    XCTAssertEqual(
      detail(.trailer),
      .bytes(SamplePhoto.plain.count)
    )
    let place = detail(.location)
    guard case .place = place else {
      XCTFail("No location")
      return
    }
  }

  /// The turned sample: one other field,
  /// a few trailing bytes, the turn.
  func testTurnedSample() throws {
    let photo = try inspect(
      SamplePhoto.turned
    )
    XCTAssertEqual(
      photo.findings.map(\.detail),
      [.count(1), .bytes(4), .turned(6)]
    )
    let field = photo.exif?.entries.last
    XCTAssertEqual(field?.field.size, 4)
  }

  func testPlainPhotoHasNothing() throws {
    let photo = try inspect(
      SamplePhoto.plain
    )
    XCTAssertTrue(photo.findings.isEmpty)
    XCTAssertNil(photo.exif)
    XCTAssertEqual(
      photo.parts.first?.role, .jfif
    )
    XCTAssertEqual(
      photo.parts.last?.role, .image
    )
  }

  func testNamesEachSegment() {
    func role(
      _ marker: UInt8,
      _ text: String = ""
    ) -> Role {
      Role(JPEGFile.Segment(
        marker: marker,
        payload: Array(text.utf8) + [0]
      ))
    }
    XCTAssertEqual(
      role(0xE0, "JFXX"), .jfifThumbnail
    )
    XCTAssertEqual(
      role(0xE0, "AVI1"), .otherApp
    )
    XCTAssertEqual(
      role(
        0xE1,
        "http://ns.adobe.com/xmp/extension/"
      ),
      .xmp
    )
    XCTAssertEqual(
      role(0xE2, "ICC_PROFILE"),
      .colorProfile
    )
    XCTAssertEqual(
      role(0xE2, "MPF"), .otherApp
    )
    XCTAssertEqual(
      role(0xEE, "Adobe"), .adobe
    )
    XCTAssertEqual(role(0xEF), .otherApp)
    XCTAssertEqual(role(0xC4), .image)
    XCTAssertTrue(
      role(0xE2, "ICC_PROFILE").isNeeded
    )
    XCTAssertFalse(role(0xFE).isNeeded)
  }

  /// A JFIF thumbnail, a color profile,
  /// other segments, GPS without a position,
  /// and dates or names without text.
  func testFindsLessCommonData() throws {
    let file = try JPEGFile(
      bytes: SamplePhoto.plain
    )
    let gps = TIFFDirectory(fields: [
      (0, .fractions([2, 1])),
    ])
    let tiff = TIFFWriter.bytes(
      TIFFDirectory(fields: [
        (0x0131, .short(1)),
        (0x0132, .text("")),
        (0x8825, .directory(gps)),
      ])
    )
    let extra: [JPEGFile.Segment] = [
      segment(0xE0, "JFXX"),
      segment(0xE1, "Exif", tiff: tiff),
      segment(0xE2, "ICC_PROFILE"),
      segment(0xE2, "MPF"),
      segment(0xE3, "Maker"),
    ]
    let photo = Inspection(file: JPEGFile(
      segments: extra + file.segments
    ))
    let pairs = photo.findings.map {
      ($0.kind, $0.detail)
    }
    let found = Dictionary(
      uniqueKeysWithValues: pairs
    )
    XCTAssertEqual(
      found[.thumbnail], .count(1)
    )
    XCTAssertEqual(
      found[.colorProfile], .count(1)
    )
    XCTAssertEqual(
      found[.otherData], .count(2)
    )
    XCTAssertEqual(
      found[.location], .count(1)
    )
    XCTAssertEqual(
      found[.software], .count(1)
    )
    XCTAssertEqual(found[.date], .count(1))
    XCTAssertTrue(photo.has(.colorProfile))
    XCTAssertFalse(photo.has(.xmp))
  }

  func testKeptKinds() {
    let kept = Kind.allCases.filter(\.isKept)
    XCTAssertEqual(
      kept, [.orientation, .colorProfile]
    )
  }

  /// A segment: `marker`, `name` and a NUL,
  /// then `tiff` (after EXIF's second NUL).
  private func segment(
    _ marker: UInt8,
    _ name: String,
    tiff: [UInt8] = []
  ) -> JPEGFile.Segment {
    let pad: [
      UInt8
    ] = tiff.isEmpty ? [] : [0]
    return JPEGFile.Segment(
      marker: marker,
      payload: Array(name.utf8) + [0] + pad
        + tiff
    )
  }
}
