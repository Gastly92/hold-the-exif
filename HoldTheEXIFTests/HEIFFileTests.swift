@testable import HoldTheEXIF
import XCTest

/// Reading and writing HEIF boxes.
final class HEIFFileTests: XCTestCase {
  private typealias Maker = HEIFMaker

  func testReadsAndWritesThePlainPhoto()
    throws {
    let file = try HEIFFile(
      bytes: SamplePhoto.plainHEIC
    )
    XCTAssertEqual(file.primary, 1)
    XCTAssertEqual(
      file.items.map(\.type), ["hvc1"]
    )
    XCTAssertEqual(
      file.properties.map(\.type),
      [
        "hvcC", "ispe", "clap", "colr",
        "pixi",
      ]
    )
    XCTAssertTrue(file.others.isEmpty)
    XCTAssertEqual(file.pixels, 64 * 64)
    XCTAssertTrue(file.hasPicture)
    XCTAssertEqual(file.turn, 1)
    XCTAssertNil(file.exif)
    XCTAssertTrue(file.profiles.isEmpty)
    XCTAssertEqual(
      try HEIFFile(bytes: file.bytes), file
    )
  }

  func testReadsTheTaggedPhoto() throws {
    let file = try HEIFFile(
      bytes: SamplePhoto.taggedHEIC
    )
    let photo = Inspection(heif: file)
    XCTAssertEqual(photo.kind, .heic)
    XCTAssertEqual(
      photo.findings.map(\.kind),
      [
        .location, .date, .camera, .lens,
        .identity, .software, .thumbnail,
        .otherExif, .xmp, .otherData,
        .orientation,
      ]
    )
    let thumbnail = photo.findings.first {
      $0.kind == .thumbnail
    }
    // The item and EXIF's own.
    XCTAssertEqual(
      thumbnail?.detail, .count(2)
    )
    XCTAssertEqual(photo.turn, 6)
    XCTAssertEqual(
      photo.parts.map(\.name),
      [
        "hvc1", "hvc1", "Exif", "mime",
        "udes",
      ]
    )
    XCTAssertEqual(
      photo.parts.map(\.role),
      [
        .image, .thumbnail, .exif, .xmp,
        .otherApp,
      ]
    )
    XCTAssertEqual(photo.trailer, 0)
    let turned = try Opening
      .inspect(SamplePhoto.turnedHEIC)
      .get()
    XCTAssertNil(turned.exif)
    XCTAssertEqual(
      turned.parts.map(\.name),
      ["hvc1", "hvc1", "mime", "udes"]
    )
  }

  /// Rotation, then mirroring, as an EXIF
  /// orientation.
  func testTurns() throws {
    let plain = try HEIFFile(
      bytes: SamplePhoto.plainHEIC
    )
    let expected = [
      [1, 8, 3, 6], [2, 7, 4, 5],
      [4, 5, 2, 7],
    ]
    let rows = expected.enumerated()
    for (mirror, row) in rows {
      for (steps, turn) in row.enumerated() {
        var boxes = [
          HEIFFile.Box(
            type: "irot",
            body: [UInt8(steps)]
          ),
        ]
        if mirror > 0 {
          boxes.append(HEIFFile.Box(
            type: "imir",
            body: [UInt8(mirror - 1)]
          ))
        }
        let file = turned(plain, boxes)
        XCTAssertEqual(file.turn, turn)
      }
    }
  }

  /// `file` with `boxes` added to its
  /// primary item's properties.
  private func turned(
    _ file: HEIFFile,
    _ boxes: [HEIFFile.Box]
  ) -> HEIFFile {
    let count = file.properties.count
    let main = file.items[0]
    let uses = boxes.indices.map {
      HEIFFile.Use(
        index: count + $0 + 1,
        essential: true
      )
    }
    return HEIFFile(
      brands: file.brands,
      handler: file.handler,
      primary: main.id,
      items: [
        HEIFFile.Item(
          id: main.id,
          type: main.type,
          flags: 0,
          name: "",
          contentType: nil,
          data: main.data,
          uses: main.uses + uses
        ),
      ],
      properties: file.properties + boxes
    )
  }

  /// Big IDs and many properties need the
  /// wider forms of each box.
  func testWritesWideForms() throws {
    let many = (0..<200).map {
      HEIFFile.Box(
        type: "free", body: [UInt8($0)]
      )
    }
    let use = HEIFFile.Use(
      index: 150, essential: true
    )
    let link = HEIFFile.Link(
      type: "cdsc", from: 2, ends: [70_000]
    )
    let file = HEIFFile(
      brands: Array("heic".utf8),
      handler: Array("pict".utf8),
      primary: 70_000,
      items: [
        HEIFFile.Item(
          id: 70_000,
          type: "hvc1",
          flags: 1,
          name: "Main",
          contentType: nil,
          data: [1, 2, 3],
          uses: [use]
        ),
        HEIFFile.Item(
          id: 2,
          type: "mime",
          flags: 0,
          name: "",
          contentType: "text/plain",
          data: [],
          uses: []
        ),
      ],
      properties: many,
      links: [link]
    )
    let back = try HEIFFile(
      bytes: file.bytes
    )
    XCTAssertEqual(back, file)
    XCTAssertEqual(
      back.properties(of: 70_000)
        .first?.body,
      [149]
    )
    XCTAssertEqual(back.pixels, 0)
  }

  /// Items in the item data box, a base
  /// offset, extent indexes, a length of 0
  /// running to the end, and boxes the app
  /// doesn't use.
  func testReadsOtherForms() throws {
    let idat = BoxWriter.box(
      "idat", [9, 8, 7, 6]
    )
    // Version 1: offsets 1 byte, lengths 1,
    // base 1, index 1.
    let iloc = BoxWriter.full(
      "iloc",
      version: 1,
      flags: 0,
      [0x11, 0x11, 0, 2]
        // Item 1: in idat, base 1, two
        // extents (index, offset, length).
        + [0, 1, 0, 1, 0, 0, 1, 0, 2]
        + [0, 0, 2, 0, 2, 0]
        // Item 2: in the file from 4 to its
        // end.
        + [0, 2, 0, 0, 0, 0, 0, 0, 1]
        + [0, 4, 0]
    )
    let grpl = BoxWriter.box("grpl", [])
    let bytes = Maker.file(
      Maker.hdlr,
      Maker.pitm,
      iloc,
      Maker.iinf(
        Maker.infe(1),
        Maker.infe(2, "zzzz", version: 3)
      ),
      idat,
      grpl,
      rest: BoxWriter.box("free", [])
    )
    let file = try HEIFFile(bytes: bytes)
    XCTAssertEqual(
      file.items[0].data, [8, 7, 6]
    )
    XCTAssertEqual(
      file.items[1].data,
      Array(bytes.dropFirst(4))
    )
    XCTAssertEqual(
      file.others.map(\.type),
      ["free", "grpl"]
    )
    XCTAssertEqual(file.otherCount, 3)
    XCTAssertEqual(
      Inspection(heif: file).parts
        .map(\.role),
      [.image] + Array(
        repeating: .otherApp, count: 3
      )
    )
  }
}
