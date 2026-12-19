@testable import HoldTheEXIF
import XCTest

/// HEIF files that are cut short or
/// malformed are refused, never read in
/// part.
final class HEIFDamageTests: XCTestCase {
  private typealias Maker = HEIFMaker

  private let entries = HEIFMaker.iinf(
    HEIFMaker.infe(1)
  )

  /// Boxes that point outside the file or
  /// can't be read.
  func testRefusesBadPlaces() {
    let cases: [[UInt8]] = [
      [],
      Maker.ftyp,
      // No location box.
      Maker.picture(entries),
      // An extent past the end.
      Maker.picture(
        Maker.iloc([1, 0, 999]),
        entries
      ),
      // Two items sharing the whole file.
      Maker.picture(
        Maker.iloc([1, 0, 0], [2, 0, 0]),
        Maker.iinf(
          Maker.infe(1), Maker.infe(2)
        )
      ),
      // An entry older than version 2.
      Maker.picture(
        Maker.iloc([1, 0, 4]),
        Maker.iinf(
          Maker.infe(1, version: 1)
        )
      ),
    ]
    refuses(cases)
  }

  /// Location boxes the app can't read.
  func testRefusesBadLocations() {
    let byItem: [UInt8] = [
      0x44, 0, 0, 1, 0, 1, 0, 2, 0, 0, 0, 0,
    ]
    let wideOffsets: [UInt8] = [
      0x90, 0, 0, 1, 0, 1, 0, 0, 0, 1,
    ]
    let manyExtents: [UInt8] = [
      0, 0, 0, 1, 0, 1, 0, 0, 0xFF, 0xFF,
    ]
    let most = BoxWriter.number(Int.max, 8)
    let one = BoxWriter.number(1, 8)
    let zero = BoxWriter.number(0, 8)
    // 8-byte offsets, lengths and bases;
    // item 1 from the file, one extent.
    let head: [UInt8] = [
      0x88, 0x80, 0, 1, 0, 1, 0, 0, 0, 0,
    ]
    let extent: [UInt8] = [0, 1]
    let cases = [
      // A location by item offset.
      BoxWriter.full(
        "iloc",
        version: 1,
        flags: 0,
        byItem
      ),
      // Offsets 9 bytes long.
      BoxWriter.full(
        "iloc", wideOffsets + zeros(13)
      ),
      // Too many extents.
      BoxWriter.full("iloc", manyExtents),
      // A base and offset too big to add.
      BoxWriter.full(
        "iloc",
        version: 1,
        flags: 0,
        head + most + extent + one + one
      ),
      // An offset and length too big to
      // add.
      BoxWriter.full(
        "iloc",
        version: 1,
        flags: 0,
        head + zero + extent + most + one
      ),
    ]
    refuses(cases.map {
      Maker.picture($0, entries)
    })
  }

  /// Boxes that are malformed or cut
  /// short.
  func testRefusesBadBoxes() {
    let free = Array("free".utf8)
    refuses([
      // A box shorter than its header.
      [0, 0, 0, 4] + free,
      // A size too big to count.
      [0, 0, 0, 1] + free + [0xFF]
        + zeros(7),
      // Cut short.
      Array(
        SamplePhoto.plainHEIC.dropLast(9)
      ),
    ])
  }

  /// A file of nothing but empty boxes is
  /// refused before it's all read.
  func testLimitsBoxes() throws {
    let free = BoxWriter.box("free", [])
    let many = (0...10_000).flatMap { _ in
      free
    }
    XCTAssertThrowsError(
      try BoxReader.boxes(many[...])
    )
    let large = [0, 0, 0, 1]
      + Array("free".utf8)
      + BoxWriter.number(16, 8)
    let sized = BoxWriter.number(0, 4)
      + Array("mdat".utf8) + [1, 2]
    let boxes = try BoxReader.boxes(
      (large + sized)[...]
    )
    XCTAssertEqual(
      boxes.map(\.body), [[], [1, 2]]
    )
  }

  private func refuses(_ cases: [[UInt8]]) {
    for bytes in cases {
      XCTAssertThrowsError(
        try HEIFFile(bytes: bytes)
      ) {
        XCTAssertEqual(
          $0 as? HEIFFile.Failure, .damaged
        )
      }
    }
  }

  private func zeros(
    _ count: Int
  ) -> [UInt8] {
    [UInt8](repeating: 0, count: count)
  }
}
