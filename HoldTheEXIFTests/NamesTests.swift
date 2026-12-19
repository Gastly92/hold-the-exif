@testable import HoldTheEXIF
import XCTest

/// What the app calls things.
final class NamesTests: XCTestCase {
  func testEveryKindHasAName() {
    let all = Kind.allCases
    XCTAssertEqual(
      Set(all.map(\.title)).count, all.count
    )
    XCTAssertTrue(
      all.allSatisfy { !$0.icon.isEmpty }
    )
    XCTAssertEqual(
      all.filter { $0.reason != nil },
      [.orientation, .colorProfile]
    )
    XCTAssertTrue(Kind.identity.countsFields)
    XCTAssertFalse(Kind.xmp.countsFields)
  }

  func testNotesWhatWentWrong() {
    let notes = [
      Report.Outcome.remaining, .lost,
    ].compactMap(\.note)
    XCTAssertEqual(Set(notes).count, 2)
    XCTAssertNil(Report.Outcome.kept.note)
  }

  func testEveryTurnHasAName() {
    let turns = (2...8).map(Detail.turn)
    XCTAssertEqual(Set(turns).count, 7)
  }

  func testEveryRoleHasAName() {
    let roles: [Role] = [
      .jfif, .exif, .xmp, .colorProfile,
      .iptc,
      .adobe, .comment, .jfifThumbnail,
      .otherApp, .image, .thumbnail,
    ]
    XCTAssertEqual(
      Set(roles.map(\.title)).count,
      roles.count
    )
  }

  func testNamesMarkers() {
    let name = JPEGFile.Segment.name
    XCTAssertEqual(name(0xE1), "APP1")
    XCTAssertEqual(name(0xC2), "SOF2")
    XCTAssertEqual(name(0xD3), "RST3")
    XCTAssertEqual(name(0xDA), "SOS")
    XCTAssertEqual(name(0x01), "0x01")
  }

  func testNamesTags() {
    func name(
      _ tag: UInt16,
      _ place: Exif.Place
    ) -> String {
      Exif.name(of: Exif.Entry(
        place: place,
        field: TIFFField(
          tag: tag, value: .bytes([])
        )
      ))
    }
    XCTAssertEqual(
      name(0x010F, .main), "Make"
    )
    XCTAssertEqual(
      name(2, .gps), "GPSLatitude"
    )
    XCTAssertEqual(name(2, .main), "0x0002")
    XCTAssertEqual(
      name(0xBEEF, .gps), "0xBEEF"
    )
  }
}
