@testable import HoldTheEXIF
import XCTest

/// Clean HEIF copies: the picture's items
/// and properties kept byte for byte, the
/// rest left out.
final class HEIFCleanerTests: XCTestCase {
  private typealias Samples = HEIFSamples
  private typealias Item = HEIFFile.Item
  private typealias Box = HEIFFile.Box

  func testCleansTheTaggedPhoto() throws {
    let file = try HEIFFile(
      bytes: SamplePhoto.taggedHEIC
    )
    let before = Inspection(heif: file)
    let clean = Cleaner.clean(file)
    XCTAssertEqual(
      clean.properties.map(\.type),
      [
        "hvcC", "ispe", "clap", "colr",
        "pixi", "irot",
      ]
    )
    XCTAssertEqual(clean.items.count, 1)
    XCTAssertTrue(clean.links.isEmpty)
    let bytes = Cleaner.bytes(of: before)
    let after = try Opening.inspect(bytes)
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
    XCTAssertEqual(
      report.kinds(.kept), [.orientation]
    )
  }

  /// Tiles, an alpha picture and its tile
  /// stay, with the properties they use but
  /// notes; a thumbnail, EXIF and links to
  /// them go.
  func testKeepsThePictureSet() {
    let file = Samples.grid(profile: nil)
    XCTAssertEqual(
      file.pictureIDs, [1, 2, 3, 4, 6]
    )
    XCTAssertEqual(file.thumbnailIDs, [7])
    let clean = Cleaner.clean(file)
    XCTAssertEqual(
      clean.items.map(\.id), [1, 2, 3, 4, 6]
    )
    XCTAssertEqual(
      clean.properties.map(\.type),
      ["ispe", "hvcC", "auxC"]
    )
    XCTAssertEqual(
      clean.items.map {
        $0.uses.map(\.index)
      },
      [[1], [2], [2], [3], [2]]
    )
    XCTAssertEqual(
      clean.links,
      [
        Samples.link("dimg", 1, [2, 3]),
        Samples.link("auxl", 4, [1]),
        Samples.link("dimg", 4, [6]),
      ]
    )
    XCTAssertTrue(clean.hasPicture)
    let before = Inspection(heif: file)
    let after = Inspection(heif: clean)
    XCTAssertEqual(
      before.picture, after.picture
    )
    // The description and depth map.
    XCTAssertEqual(
      before.findings.map(\.detail),
      [.count(1), .count(2)]
    )
    XCTAssertEqual(
      before.findings.map(\.kind),
      [.thumbnail, .otherData]
    )
  }

  /// A color profile stays, unchanged.
  func testKeepsTheColorProfile() throws {
    let profile = Box(
      type: "colr",
      body: Array("prof".utf8) + [1, 2, 3]
    )
    let file = Samples.grid(profile: profile)
    let before = Inspection(heif: file)
    XCTAssertEqual(
      before.profiles, [profile.body]
    )
    let after = Inspection(
      heif: try HEIFFile(
        bytes: Cleaner.clean(file).bytes
      )
    )
    let report = Report(
      before: before, after: after
    )
    XCTAssertTrue(report.isClean)
    XCTAssertEqual(
      report.kinds(.kept), [.colorProfile]
    )
  }

  /// A JPEG and a HEIC never hold the same
  /// picture.
  func testComparesFormats() throws {
    let jpeg = try Opening
      .inspect(SamplePhoto.plain)
      .get()
    let heic = try Opening
      .inspect(SamplePhoto.plainHEIC)
      .get()
    XCTAssertFalse(
      Report(before: jpeg, after: heic)
        .sameImage
    )
  }

  /// Shared properties are kept once; the
  /// primary item and the order of tiles
  /// count.
  func testComparesThePicture() {
    let file = Samples.grid(profile: nil)
    XCTAssertEqual(
      file.picture.properties.map(\.type),
      ["ispe", "hvcC", "auxC"]
    )
    let swapped = HEIFFile(
      brands: file.brands,
      handler: file.handler,
      primary: file.primary,
      items: file.items,
      properties: file.properties,
      links: [
        Samples.link("dimg", 1, [3, 2]),
      ]
        + file.links.dropFirst()
    )
    let moved = HEIFFile(
      brands: file.brands,
      handler: file.handler,
      primary: 2,
      items: file.items,
      properties: file.properties,
      links: file.links
    )
    for other in [swapped, moved] {
      let report = Report(
        before: Inspection(heif: file),
        after: Inspection(heif: other)
      )
      XCTAssertFalse(report.sameImage)
    }
  }
}
