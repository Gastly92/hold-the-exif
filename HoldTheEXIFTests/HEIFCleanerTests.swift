@testable import HoldTheEXIF
import XCTest

/// Clean HEIF copies: the picture's items
/// and properties kept byte for byte, the
/// rest left out.
final class HEIFCleanerTests: XCTestCase {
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
    let file = grid(profile: nil)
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
        link("dimg", 1, [2, 3]),
        link("auxl", 4, [1]),
        link("dimg", 4, [6]),
      ]
    )
    XCTAssertTrue(clean.hasPicture)
    let before = Inspection(heif: file)
    let after = Inspection(heif: clean)
    XCTAssertEqual(
      before.imageBytes, after.imageBytes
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
    let file = grid(profile: profile)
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

  func testNeedsAPicture() {
    let none = HEIFFile(
      brands: [],
      handler: [],
      primary: 5,
      items: [item(1, "Exif", data: [0, 0])],
      properties: []
    )
    XCTAssertFalse(none.hasPicture)
    // A short EXIF item, and one whose
    // offset runs past its end.
    XCTAssertNil(none.exif)
    let past = HEIFFile(
      brands: [],
      handler: [],
      primary: 1,
      items: [
        item(
          1, "Exif", data: [0, 0, 0, 9, 1]
        ),
      ],
      properties: []
    )
    XCTAssertNil(past.exif)
    let bytes = HEIFFile(
      brands: Array("heic".utf8),
      handler: [],
      primary: 1,
      items: [item(1, "grid", data: [])],
      properties: []
    ).bytes
    XCTAssertEqual(
      Opening.inspect(bytes).map(\.kind),
      .failure(.damaged)
    )
  }

  func testRefusesHugePictures() {
    let size = BoxWriter.number(0, 4)
      + BoxWriter.number(20_000, 4)
      + BoxWriter.number(20_000, 4)
    let file = HEIFFile(
      brands: Array("heic".utf8),
      handler: [],
      primary: 1,
      items: [
        item(
          1, "hvc1", data: [1], uses: [1]
        ),
      ],
      properties: [
        Box(type: "ispe", body: size),
      ]
    )
    XCTAssertEqual(file.pixels, 400_000_000)
    XCTAssertEqual(
      Opening.inspect(file.bytes)
        .map(\.kind),
      .failure(.tooLarge)
    )
  }

  /// A grid of two tiles (one missing),
  /// with an alpha grid of one tile, a
  /// thumbnail, EXIF and a description.
  private func grid(
    profile: Box?
  ) -> HEIFFile {
    let more = profile == nil ? [] : [5]
    let properties = [
      Box(type: "ispe", body: [0, 0, 0, 0]),
      Box(type: "hvcC", body: [1]),
      Box(type: "udes", body: [0, 0, 0, 0]),
      Box(type: "auxC", body: [2]),
    ] + (profile.map { [$0] } ?? [])
    return HEIFFile(
      brands: Array("heic".utf8),
      handler: Array("pict".utf8),
      primary: 1,
      items: [
        item(1, "grid", uses: [1, 3] + more),
        item(2, "hvc1", uses: [2]),
        item(3, "hvc1", uses: [2]),
        item(4, "grid", uses: [4]),
        item(6, "hvc1", uses: [2]),
        item(7, "hvc1", uses: [2, 1]),
        item(8, "Exif", data: [0, 0, 0, 0]),
      ],
      properties: properties,
      links: [
        link("dimg", 1, [2, 3, 99]),
        link("auxl", 4, [1]),
        link("dimg", 4, [6]),
        link("thmb", 7, [1]),
        link("cdsc", 8, [1]),
      ]
    )
  }

  private func link(
    _ type: String,
    _ from: UInt32,
    _ ends: [UInt32]
  ) -> HEIFFile.Link {
    .init(type: type, from: from, ends: ends)
  }

  /// An item with `uses` (places from 1);
  /// its data is its ID unless given.
  private func item(
    _ id: UInt32,
    _ type: String,
    data: [UInt8]? = nil,
    uses: [Int] = []
  ) -> Item {
    Item(
      id: id,
      type: type,
      flags: 0,
      name: "Item \(id)",
      contentType: nil,
      data: data ?? [UInt8(id)],
      uses: uses.map {
        .init(index: $0, essential: false)
      }
    )
  }
}
