@testable import HoldTheEXIF
import PhotosUI
import SwiftUI
import UniformTypeIdentifiers
import XCTest

/// Picking a photo in Photos or Files.
@MainActor
final class PickingTests: XCTestCase {
  private let folder = FileManager.default
    .temporaryDirectory
    .appending(path: UUID().uuidString)

  private var exports: Exports {
    Exports(folder: folder)
  }

  override func tearDown() {
    try? FileManager.default
      .removeItem(at: folder)
  }

  /// A file holding `bytes`, as if picked
  /// in Files.
  private func file(
    _ bytes: [UInt8]
  ) throws -> URL {
    try FileManager.default.createDirectory(
      at: folder,
      withIntermediateDirectories: true
    )
    let url = folder.appending(
      path: "Trip.jpg"
    )
    try Data(bytes).write(to: url)
    return url
  }

  func testOpensFilesFromFiles()
    async throws {
    let session = Session(store: exports)
    session.receive(.cancelled)
    XCTAssertTrue(session.isAtStart)
    session.receive(.failed)
    XCTAssertEqual(
      session.problem, .unreadable
    )
    let url = try file(SamplePhoto.plain)
    session.receive(.files([url]))
    XCTAssertTrue(
      session.isOpening(video: false)
    )
    await session.working?.value
    let photo = try XCTUnwrap(session.photo)
    XCTAssertEqual(photo.name, "Trip.jpg")
    let missing = folder.appending(
      path: "None"
    )
    session.receive(.files([missing]))
    await session.working?.value
    XCTAssertEqual(
      session.problem, .unreadable
    )
  }

  func testRefusesHugeFiles() throws {
    let url = try file([])
    let handle = try FileHandle(
      forWritingTo: url
    )
    try handle.truncate(
      atOffset: UInt64(Opening.limit + 1)
    )
    try handle.close()
    let read = Session.readNow(url)
    XCTAssertEqual(read, .failure(.tooLarge))
  }

  func testSaysWhenAFileCantBeRead()
    throws {
    let url = try file([1, 2, 3])
    try FileManager.default.setAttributes(
      [.posixPermissions: 0],
      ofItemAtPath: url.path(
        percentEncoded: false
      )
    )
    let read = Session.readNow(url)
    XCTAssertEqual(
      read, .failure(.unreadable)
    )
    // Ending access that was never granted
    // is harmless.
    Session.release(url, scoped: true)
    Session.release(url, scoped: false)
  }

  func testTellsFilePicksApart() {
    let cancel = CocoaError(.userCancelled)
    let other = CocoaError(.fileReadUnknown)
    let url = URL(filePath: "/tmp/a.jpg")
    func name(
      _ result: Result<[URL], any Error>
    ) -> String {
      switch FilePick(result) {
      case .cancelled:
        "cancelled"
      case .failed:
        "failed"
      case .files(let urls):
        urls.map { $0.path() }.joined()
      }
    }
    XCTAssertEqual(
      name(.failure(cancel)), "cancelled"
    )
    XCTAssertEqual(
      name(.failure(other)), "failed"
    )
    XCTAssertEqual(
      name(.success([url])), "/tmp/a.jpg"
    )
    XCTAssertEqual(
      name(.success([])), "cancelled"
    )
  }

  /// The Files picker's callback hops to the
  /// main actor before opening.
  func testImportsOnMain() async throws {
    let session = Session(store: exports)
    let url = try file(SamplePhoto.plain)
    session.importFile(.success([url]))
    var tries = 0
    while session.working == nil,
      tries < 100 {
      await Task.yield()
      tries += 1
    }
    await session.working?.value
    XCTAssertNotNil(session.photo)
  }

  func testLoadsFromPhotos() async {
    let session = Session(store: exports)
    await session.load(
      from: Source(data: SamplePhoto.plain),
      request: session.request
    )
    XCTAssertEqual(
      session.photo?.isLive, false
    )
    await session.load(
      from: Source(
        data: SamplePhoto.plain, live: true
      ),
      request: session.request
    )
    XCTAssertEqual(
      session.photo?.isLive, true
    )
    await session.load(
      from: Source(data: nil),
      request: session.request
    )
    XCTAssertEqual(
      session.problem, .unreadable
    )
  }

  /// A Photos item is a Live Photo when
  /// its types say so.
  func testTellsLivePhotos() {
    let data = Data(SamplePhoto.plain)
    let live = Picked(
      data, types: [.livePhoto, .heic]
    )
    XCTAssertTrue(live.isLive)
    XCTAssertEqual(
      live.bytes, SamplePhoto.plain
    )
    let still = Picked(data, types: [.heic])
    XCTAssertFalse(still.isLive)
  }

  /// A slow Photos pick that finishes after
  /// a newer pick, or after Choose Another,
  /// changes nothing.
  func testIgnoresLatePicks() async throws {
    let session = Session(store: exports)
    let late = Source(
      data: SamplePhoto.tagged
    )
    let first = session.request
    let url = try file(SamplePhoto.plain)
    session.receive(.files([url]))
    await session.working?.value
    await session.load(
      from: late, request: first
    )
    XCTAssertEqual(
      session.photo?.name, "Trip.jpg"
    )
    let second = session.request
    session.startOver()
    await session.load(
      from: late, request: second
    )
    XCTAssertTrue(session.isAtStart)
  }

  /// Picking another photo right after
  /// Start Over still deletes the copy.
  func testClearsBeforeAPick() async throws {
    let out = folder.appending(path: "Out")
    let session = Session(
      store: Exports(folder: out)
    )
    await session.open(
      SamplePhoto.tagged,
      name: nil,
      request: session.request
    )
    session.clean()
    await session.working?.value
    let copy = try XCTUnwrap(session.copy)
    session.startOver()
    let url = try file(SamplePhoto.plain)
    session.receive(.files([url]))
    await session.clearing?.value
    await session.working?.value
    XCTAssertNotNil(session.photo)
    XCTAssertFalse(
      FileManager.default.fileExists(
        atPath: copy.url.path(
          percentEncoded: false
        )
      )
    )
  }

  /// A Photos pick loads in the background;
  /// one this test can't load is reported
  /// as unreadable. Closing the picker (no
  /// pick) changes nothing.
  func testPicksFromPhotos() async {
    let session = Session(store: exports)
    session.photoItems = []
    XCTAssertNil(session.working)
    session.photoItems = [
      PhotosPickerItem(itemIdentifier: "x"),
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
    XCTAssertEqual(
      session.problem, .unreadable
    )
  }
}

/// Gives fixed bytes, as Photos would.
private struct Source: PhotoSource {
  let data: [UInt8]?
  var live = false

  func pick() -> Pick? {
    data.map {
      .photo(Picked(bytes: $0, isLive: live))
    }
  }
}
