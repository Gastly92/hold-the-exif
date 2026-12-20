@testable import HoldTheEXIF
import XCTest

/// Saving and deleting clean copies.
final class ExportsTests: XCTestCase {
  private let exports = Exports(
    folder: FileManager.default
      .temporaryDirectory
      .appending(path: UUID().uuidString)
  )

  override func tearDown() {
    exports.clear()
  }

  func testSavesEachCopyApart() throws {
    let one = try exports.save(
      [1, 2], number: nil
    )
    let two = try exports.save(
      [3], number: 2
    )
    XCTAssertEqual(
      one.lastPathComponent, "Photo.jpg"
    )
    let heic = try exports.save(
      SamplePhoto.plainHEIC, number: nil
    )
    XCTAssertEqual(
      heic.lastPathComponent, "Photo.heic"
    )
    XCTAssertEqual(
      two.lastPathComponent, "Photo 2.jpg"
    )
    XCTAssertNotEqual(one, two)
    XCTAssertEqual(
      try Data(contentsOf: one), Data([1, 2])
    )
    exports.clear()
    XCTAssertFalse(
      FileManager.default.fileExists(
        atPath: one.path(
          percentEncoded: false
        )
      )
    )
  }

  func testFailsWhereItCantWrite() throws {
    let file = try exports.save(
      [1], number: nil
    )
    let blocked = Exports(folder: file)
    XCTAssertThrowsError(
      try blocked.save([1], number: 1)
    )
  }

  func testDefaultsToTemporaryFiles() {
    XCTAssertEqual(
      Exports().folder.lastPathComponent,
      "Copies"
    )
  }
}
