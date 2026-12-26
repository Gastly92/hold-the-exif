@testable import HoldTheEXIF
import XCTest

/// Try Again for a video: the file kept
/// for it outlives a failed copy.
@MainActor
final class VideoRetryTests: XCTestCase {
  private let folder = FileManager.default
    .temporaryDirectory
    .appending(path: UUID().uuidString)

  override func tearDown() {
    try? FileManager.default
      .removeItem(at: folder)
    Videos.clear()
  }

  /// The videos kept.
  private func kept() -> [URL] {
    let all = try? FileManager.default
      .contentsOfDirectory(
        at: Videos.folder,
        includingPropertiesForKeys: nil
      )
    return all ?? []
  }

  /// A video's copy fails once: the video
  /// kept stays through the problem
  /// screen, Try Again makes a clean copy
  /// from it without picking again, and
  /// Start Over deletes it.
  func testTriesAFailedVideoCopyAgain()
    async throws {
    try FileManager.default.createDirectory(
      at: folder,
      withIntermediateDirectories: true
    )
    let url = folder.appending(
      path: "Trip.mov"
    )
    try Data(SamplePhoto.taggedVideo)
      .write(to: url)
    let store = FailingOnce(
      exports: Exports(
        folder: folder.appending(path: "Out")
      ),
      mark: folder.appending(path: "Failed")
    )
    let session = Session(store: store)
    session.receive(.files([url]))
    await session.working?.value
    XCTAssertEqual(kept().count, 1)
    session.clean()
    await session.working?.value
    XCTAssertEqual(
      session.problem, .notSaved
    )
    XCTAssertEqual(kept().count, 1)
    session.retry()
    await session.working?.value
    let copy = try XCTUnwrap(session.copy)
    XCTAssertTrue(copy.report.isClean)
    XCTAssertEqual(kept().count, 1)
    session.startOver()
    XCTAssertEqual(kept(), [])
  }
}

/// Fails the first video copy, as if
/// storage ran out, then saves as usual.
/// What failed is marked by a file at
/// `mark`, outside the copies' folder,
/// which each copy clears.
private struct FailingOnce: CopyStore {
  let exports: Exports
  let mark: URL

  func save(
    _ bytes: [UInt8], number: Int?
  ) throws -> URL {
    try exports.save(bytes, number: number)
  }

  func copy(
    _ url: URL, named name: String
  ) throws -> URL {
    let failed = FileManager.default
      .fileExists(
        atPath: mark.path(
          percentEncoded: false
        )
      )
    guard failed else {
      try Data().write(to: mark)
      throw CocoaError(.fileWriteOutOfSpace)
    }
    return try exports.copy(url, named: name)
  }

  func clear() {
    exports.clear()
  }
}
