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
      [1, 2], as: "Trip.JPG"
    )
    let two = try exports.save(
      [3], as: "Trip.JPG"
    )
    XCTAssertEqual(
      one.lastPathComponent, "Trip.JPG"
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

  func testNamesCopiesSafely() {
    let cases: [(String?, String)] = [
      ("Beach.jpeg", "Beach.jpeg"),
      (nil, "Photo.jpg"),
      ("Notes.txt", "Photo.jpg"),
      ("a/b.jpg", "Photo.jpg"),
      (".jpg", "Photo.jpg"),
    ]
    for (name, expected) in cases {
      XCTAssertEqual(
        Exports.fileName(name), expected
      )
    }
  }

  func testFailsWhereItCantWrite() throws {
    let file = try exports.save(
      [1], as: nil
    )
    let blocked = Exports(folder: file)
    XCTAssertThrowsError(
      try blocked.save([1], as: nil)
    )
  }

  func testDefaultsToTemporaryFiles() {
    XCTAssertEqual(
      Exports().folder.lastPathComponent,
      "Copies"
    )
  }
}
