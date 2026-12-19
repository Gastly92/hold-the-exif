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
    let one = try exports.save([1, 2])
    let two = try exports.save([3])
    XCTAssertEqual(
      one.lastPathComponent, "Photo.jpg"
    )
    let heic = try exports.save(
      SamplePhoto.plainHEIC
    )
    XCTAssertEqual(
      heic.lastPathComponent, "Photo.heic"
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
    let file = try exports.save([1])
    let blocked = Exports(folder: file)
    XCTAssertThrowsError(
      try blocked.save([1])
    )
  }

  func testDefaultsToTemporaryFiles() {
    XCTAssertEqual(
      Exports().folder.lastPathComponent,
      "Copies"
    )
  }
}
