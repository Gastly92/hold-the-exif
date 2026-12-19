@testable import HoldTheEXIF
import XCTest

/// Clean copies made one at a time, with
/// late work touching no file.
final class ExporterTests: XCTestCase {
  private let folder = FileManager.default
    .temporaryDirectory
    .appending(path: UUID().uuidString)

  override func tearDown() {
    try? FileManager.default
      .removeItem(at: folder)
  }

  private func exists(_ url: URL) -> Bool {
    FileManager.default.fileExists(
      atPath: url.path(percentEncoded: false)
    )
  }

  /// A copy or clear that arrives after
  /// newer work does nothing.
  func testIgnoresLateWork() async throws {
    let exporter = Exporter(
      store: Exports(folder: folder)
    )
    let photo = Inspection(
      file: try JPEGFile(
        bytes: SamplePhoto.tagged
      )
    )
    let made = await exporter.copy(
      of: photo, generation: 2
    )
    let copy = try XCTUnwrap(made).get()
    XCTAssertTrue(exists(copy.url))
    let late = await exporter.copy(
      of: photo, generation: 1
    )
    XCTAssertNil(late)
    await exporter.clear(generation: 1)
    XCTAssertTrue(exists(copy.url))
    await exporter.clear(generation: 3)
    XCTAssertFalse(exists(copy.url))
  }
}
