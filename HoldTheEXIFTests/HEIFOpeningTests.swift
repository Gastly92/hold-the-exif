@testable import HoldTheEXIF
import XCTest

/// Opening HEIF photos: what's refused.
final class HEIFOpeningTests: XCTestCase {
  private typealias Samples = HEIFSamples
  private typealias Box = HEIFFile.Box

  func testNeedsAPicture() {
    let none = HEIFFile(
      brands: [],
      handler: [],
      primary: 5,
      items: [
        Samples.item(1, "Exif", data: [0]),
      ],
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
        Samples.item(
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
      items: [
        Samples.item(1, "grid", data: []),
      ],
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
        Samples.item(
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
    // Sides too big to multiply, and a
    // side of 0.
    let cases: [(Int, Problem)] = [
      (0xFFFF_FFFF, .tooLarge),
      (0, .damaged),
    ]
    for (side, problem) in cases {
      let bytes = sized(side).bytes
      XCTAssertEqual(
        Opening.inspect(bytes).map(\.kind),
        .failure(problem)
      )
    }
  }

  /// A picture `side` pixels square.
  private func sized(
    _ side: Int
  ) -> HEIFFile {
    let size = BoxWriter.number(0, 4)
      + BoxWriter.number(side, 4)
      + BoxWriter.number(side, 4)
    return HEIFFile(
      brands: Array("heic".utf8),
      handler: [],
      primary: 1,
      items: [
        Samples.item(1, "hvc1", uses: [1]),
      ],
      properties: [
        Box(type: "ispe", body: size),
      ]
    )
  }

  /// A property the app doesn't know is
  /// left out and reported, or refused if
  /// the picture needs it.
  func testHandlesUnknownProperties()
    throws {
    let plain = try HEIFFile(
      bytes: SamplePhoto.plainHEIC
    )
    func with(essential: Bool) -> [UInt8] {
      let main = plain.items[0]
      let count = plain.properties.count
      let use = HEIFFile.Use(
        index: count + 1,
        essential: essential
      )
      return HEIFFile(
        brands: plain.brands,
        handler: plain.handler,
        primary: main.id,
        items: [
          HEIFFile.Item(
            id: main.id,
            type: main.type,
            flags: 0,
            name: "",
            contentType: nil,
            data: main.data,
            uses: main.uses + [use]
          ),
        ],
        properties: plain.properties + [
          Box(type: "zzzz", body: [1]),
        ]
      ).bytes
    }
    let before = try Opening
      .inspect(with(essential: false))
      .get()
    XCTAssertEqual(
      before.findings.map(\.kind),
      [.otherData]
    )
    let after = try Opening
      .inspect(Cleaner.bytes(of: before))
      .get()
    XCTAssertTrue(
      Report(before: before, after: after)
        .isClean
    )
    XCTAssertEqual(
      Opening.inspect(with(essential: true))
        .map(\.kind),
      .failure(.unknownPart)
    )
  }
}
