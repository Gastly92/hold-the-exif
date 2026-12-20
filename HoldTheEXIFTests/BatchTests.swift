@testable import HoldTheEXIF
import PhotosUI
import SwiftUI
import XCTest

/// Cleaning several photos at once: each
/// is checked on its own, numbered, and
/// only copies that pass are offered.
@MainActor
final class BatchTests: XCTestCase {
  private let folder = FileManager.default
    .temporaryDirectory
    .appending(path: UUID().uuidString)

  override func tearDown() {
    try? FileManager.default
      .removeItem(at: folder)
  }

  /// A session saving copies in `Out`.
  private func session() -> Session {
    let out = folder.appending(path: "Out")
    return Session(
      store: Exports(folder: out)
    )
  }

  /// A file named `name` holding `bytes`.
  private func file(
    _ bytes: [UInt8],
    _ name: String
  ) throws -> URL {
    try FileManager.default.createDirectory(
      at: folder,
      withIntermediateDirectories: true
    )
    let url = folder.appending(path: name)
    try Data(bytes).write(to: url)
    return url
  }

  /// Files picked together are cleaned in
  /// order, named by number, not by file.
  func testCleansSeveralFiles()
    async throws {
    let session = session()
    let urls = [
      try file(SamplePhoto.tagged, "A.jpg"),
      try file(
        SamplePhoto.taggedHEIC, "B.heic"
      ),
      try file(SamplePhoto.damaged, "C.jpg"),
    ]
    session.receive(.files(urls))
    await session.working?.value
    let all = try XCTUnwrap(session.batch)
    XCTAssertEqual(
      all.map(\.number), [1, 2, 3]
    )
    let names = all.compactMap {
      $0.copy?.url.lastPathComponent
    }
    XCTAssertEqual(
      names, ["Photo 1.jpg", "Photo 2.heic"]
    )
    XCTAssertEqual(all[2].problem, .damaged)
    XCTAssertFalse(all[2].passed)
    XCTAssertNil(all[0].problem)
    XCTAssertEqual(
      Cleaned.passed(all).count, 2
    )
  }

  /// Videos picked in Files with photos
  /// are cleaned with them, each kind
  /// numbered on its own; the files kept
  /// to read the videos are deleted.
  func testCleansVideosWithPhotos()
    async throws {
    let session = session()
    let video = SamplePhoto.taggedVideo
    let urls = [
      try file(video, "A.mov"),
      try file(video, "B.mov"),
      try file(SamplePhoto.tagged, "C.jpg"),
      try file(
        SamplePhoto.taggedPNG, "D.png"
      ),
    ]
    session.receive(.files(urls))
    await session.working?.value
    let all = try XCTUnwrap(session.batch)
    XCTAssertEqual(
      all.map(\.number), [1, 2, 3, 4]
    )
    XCTAssertEqual(
      all.map(\.named), [1, 2, 1, 2]
    )
    let names = all.compactMap {
      $0.copy?.url.lastPathComponent
    }
    XCTAssertEqual(names, [
      "Video 1.mov", "Video 2.mov",
      "Photo 1.jpg", "Photo 2.png",
    ])
    XCTAssertEqual(
      Cleaned.passed(all).count, 4
    )
    let kept = try? FileManager.default
      .contentsOfDirectory(
        at: Videos.folder,
        includingPropertiesForKeys: nil
      )
    XCTAssertEqual(kept ?? [], [])
  }

  /// A photo named like a video is
  /// listed and copied as a photo.
  func testGoesByWhatAFileHolds()
    async throws {
    let session = session()
    let urls = [
      try file(SamplePhoto.tagged, "A.mov"),
      try file(
        SamplePhoto.taggedVideo, "B.mov"
      ),
    ]
    session.receive(.files(urls))
    await session.working?.value
    let all = try XCTUnwrap(session.batch)
    XCTAssertEqual(
      all.map(\.isVideo), [false, true]
    )
    let names = all.compactMap {
      $0.copy?.url.lastPathComponent
    }
    XCTAssertEqual(
      names, ["Photo 1.jpg", "Video 1.mov"]
    )
  }

  /// A video refused before it's copied
  /// still shows as a video.
  func testNamesARefusedVideo()
    async throws {
    let session = session()
    let huge = try file(
      SamplePhoto.plainVideo, "B.mov"
    )
    let handle = try FileHandle(
      forWritingTo: huge
    )
    try handle.truncate(
      atOffset: UInt64(
        Opening.videoLimit + 1
      )
    )
    try handle.close()
    let photo = try file(
      SamplePhoto.tagged, "A.jpg"
    )
    session.receive(.files([photo, huge]))
    await session.working?.value
    let all = try XCTUnwrap(session.batch)
    XCTAssertEqual(
      all.map(\.isVideo), [false, true]
    )
    XCTAssertEqual(
      all[1].problem, .videoTooLarge
    )
  }

  /// Each copy says what was removed.
  func testSumsUpEachCopy() async throws {
    let session = session()
    let sources = [
      Given(SamplePhoto.tagged),
      Given(SamplePhoto.plain),
    ]
    await session.clean(
      sources, request: session.request
    )
    let all = try XCTUnwrap(session.batch)
    XCTAssertTrue(
      all[0].summary.hasPrefix("Removed ")
    )
    XCTAssertEqual(
      all[1].summary,
      "Nothing needed removing"
    )
    XCTAssertEqual(
      all.map(\.isLive), [false, false]
    )
  }

  /// A photo that can't be read, or fails
  /// to load, has no copy.
  func testNotesUnreadablePhotos()
    async throws {
    let session = session()
    await session.clean(
      [Given(nil), Given(nil, fails: true)],
      request: session.request
    )
    let all = try XCTUnwrap(session.batch)
    XCTAssertEqual(
      all.map(\.problem),
      [.unreadable, .livePhoto]
    )
  }

  /// Several Photos items are cleaned
  /// together; ones this test can't load
  /// have no copy.
  func testCleansSeveralFromPhotos() async {
    let session = session()
    session.photoItems = [
      PhotosPickerItem(itemIdentifier: "a"),
      PhotosPickerItem(itemIdentifier: "b"),
    ]
    let loaded = expectation(
      description: "loaded"
    )
    let task = session.working
    Task {
      await task?.value
      loaded.fulfill()
    }
    await fulfillment(
      of: [loaded], timeout: 10
    )
    XCTAssertEqual(session.batch?.count, 2)
  }

  /// More photos than a batch takes are
  /// refused before any is read.
  func testRefusesTooMany() {
    let session = session()
    let many = Array(
      repeating: Given(SamplePhoto.plain),
      count: Opening.batchLimit + 1
    )
    session.clean(many)
    XCTAssertEqual(
      session.problem, .tooMany
    )
    XCTAssertNil(session.working)
  }

  /// Cancelling while a photo loads stops
  /// the batch: the next photo is never
  /// read, even though this one failed.
  func testStopsWhenCancelled() async {
    let session = session()
    let loads = Loads()
    let cancel = Hook {
      await session.startOver()
    }
    let next = Hook { await loads.add() }
    session.clean([cancel, next])
    await session.working?.value
    let count = await loads.count
    XCTAssertEqual(count, 0)
    XCTAssertTrue(session.isAtStart)
  }

  /// A photo that loads after Cancel is
  /// dropped before it's inspected.
  func testDropsALoadAfterCancel() async {
    let session = session()
    let late = Hook(
      bytes: SamplePhoto.tagged
    ) {
      await session.startOver()
    }
    let picked = await session.picked(
      from: late, request: session.request
    )
    XCTAssertNil(picked)
    XCTAssertTrue(session.isAtStart)
  }

  /// A batch overtaken by newer work stops
  /// and shows nothing.
  func testIgnoresLateBatches() async {
    let session = session()
    let old = session.request
    session.clean([Given(SamplePhoto.plain)])
    await session.working?.value
    XCTAssertNotNil(session.batch)
    session.startOver()
    await session.clearing?.value
    await session.clean(
      [Given(SamplePhoto.plain)],
      request: old
    )
    XCTAssertTrue(session.isAtStart)
  }
}

/// Gives fixed bytes, or fails.
private struct Given: PhotoSource {
  let data: [UInt8]?
  let fails: Bool

  init(
    _ data: [UInt8]?,
    fails: Bool = false
  ) {
    self.data = data
    self.fails = fails
  }

  func pick() throws -> Pick? {
    if fails {
      throw Problem.livePhoto
    }
    return data.map {
      .photo(
        Picked(bytes: $0, isLive: false)
      )
    }
  }
}

/// Runs `action` as it loads, then gives
/// `bytes`, or fails without them.
private struct Hook: PhotoSource {
  var bytes: [UInt8]?
  let action: @Sendable () async -> Void

  func pick() async throws -> Pick? {
    await action()
    guard let bytes else {
      throw Problem.damaged
    }
    return .photo(Picked(
      bytes: bytes, isLive: false
    ))
  }
}

/// Counts the photos loaded.
private actor Loads {
  private(set) var count = 0

  func add() {
    count += 1
  }
}
