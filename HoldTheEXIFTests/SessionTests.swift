@testable import HoldTheEXIF
import PhotosUI
import SwiftUI
import XCTest

/// The app's flow, from picking a photo to
/// a checked copy.
@MainActor
final class SessionTests: XCTestCase {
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

  func testOpensAPhoto() throws {
    let session = Session(store: exports)
    let tagged = SamplePhoto.tagged
    session.open(tagged, name: "A.jpg")
    let photo = try XCTUnwrap(session.photo)
    XCTAssertEqual(photo.name, "A.jpg")
    XCTAssertTrue(
      photo.inspection.has(.location)
    )
    session.open(nil, name: nil)
    XCTAssertEqual(
      session.problem, .unreadable
    )
    session.open(SamplePhoto.heic, name: nil)
    XCTAssertEqual(
      session.problem,
      .unsupported(.heic)
    )
  }

  /// The copy is saved, read back from disk
  /// and checked; the original is untouched.
  func testMakesACheckedCopy() throws {
    let session = Session(store: exports)
    let original = SamplePhoto.tagged
    session.open(original, name: "A.jpg")
    session.clean()
    let copy = try XCTUnwrap(session.copy)
    XCTAssertTrue(copy.report.isClean)
    // Named neutrally, not after the photo.
    XCTAssertEqual(
      copy.url.lastPathComponent,
      "Photo.jpg"
    )
    let saved = try Data(
      contentsOf: copy.url
    )
    XCTAssertEqual(
      [UInt8](saved), copy.bytes
    )
    XCTAssertLessThan(
      saved.count, original.count
    )
    // Only a photo can be cleaned.
    session.clean()
    XCTAssertNotNil(session.copy)
    session.startOver()
    let path = copy.url.path(
      percentEncoded: false
    )
    XCTAssertFalse(
      FileManager.default.fileExists(
        atPath: path
      )
    )
    XCTAssertTrue(session.isAtStart)
  }

  func testSaysWhenACopyFails() {
    let tagged = SamplePhoto.tagged
    let failing = Session(
      store: FailingStore()
    )
    failing.open(tagged, name: nil)
    failing.clean()
    XCTAssertEqual(
      failing.problem, .notSaved
    )
    let lost = Session(store: LosingStore())
    lost.open(tagged, name: nil)
    lost.clean()
    XCTAssertEqual(lost.problem, .unchecked)
  }

  func testOpensFilesFromFiles() throws {
    let session = Session(store: exports)
    session.receive(.cancelled)
    XCTAssertTrue(session.isAtStart)
    session.receive(.failed)
    XCTAssertEqual(
      session.problem, .unreadable
    )
    let url = try file(SamplePhoto.plain)
    session.receive(.file(url))
    let photo = try XCTUnwrap(session.photo)
    XCTAssertEqual(photo.name, "Trip.jpg")
    let missing = folder.appending(
      path: "None"
    )
    session.receive(.file(missing))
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
    XCTAssertEqual(
      Session.read(url),
      .failure(.tooLarge)
    )
  }

  func testSaysWhenAFileCantBeRead() throws {
    let url = try file([1, 2, 3])
    try FileManager.default.setAttributes(
      [.posixPermissions: 0],
      ofItemAtPath: url.path(
        percentEncoded: false
      )
    )
    XCTAssertEqual(
      Session.read(url),
      .failure(.unreadable)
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
      _ result: Result<URL, any Error>
    ) -> String {
      switch FilePick(result) {
      case .cancelled:
        "cancelled"
      case .failed:
        "failed"
      case .file(let url):
        url.path()
      }
    }
    XCTAssertEqual(
      name(.failure(cancel)), "cancelled"
    )
    XCTAssertEqual(
      name(.failure(other)), "failed"
    )
    XCTAssertEqual(
      name(.success(url)), "/tmp/a.jpg"
    )
  }

  /// The Files picker's callback hops to the
  /// main actor before opening.
  func testImportsOnMain() async throws {
    let session = Session(store: exports)
    let url = try file(SamplePhoto.plain)
    session.importFile(.success(url))
    var tries = 0
    while session.photo == nil, tries < 100 {
      await Task.yield()
      tries += 1
    }
    XCTAssertNotNil(session.photo)
  }

  func testLoadsFromPhotos() async {
    let session = Session(store: exports)
    let bytes = Data(SamplePhoto.plain)
    await session.load(
      from: Source(data: bytes),
      request: session.request
    )
    XCTAssertNotNil(session.photo)
    await session.load(
      from: Source(data: nil),
      request: session.request
    )
    XCTAssertEqual(
      session.problem, .unreadable
    )
  }

  /// A slow Photos pick that finishes after
  /// a newer pick, or after Choose Another,
  /// changes nothing.
  func testIgnoresLatePicks() async throws {
    let session = Session(store: exports)
    let late = Source(
      data: Data(SamplePhoto.tagged)
    )
    let first = session.request
    let url = try file(SamplePhoto.plain)
    session.receive(.file(url))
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

  /// A Photos pick loads in the background;
  /// one this test can't load is reported
  /// as unreadable. Closing the picker (no
  /// pick) changes nothing.
  func testPicksFromPhotos() async {
    let session = Session(store: exports)
    session.photoItem = nil
    XCTAssertNil(session.loading)
    session.photoItem = PhotosPickerItem(
      itemIdentifier: "none"
    )
    let loaded = expectation(
      description: "loaded"
    )
    let task = session.loading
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

  /// Each screen's session is at its state.
  func testScreensHaveTheirState() throws {
    func copy(_ screen: ScreenID) -> Copy? {
      screen.session(store: exports).copy
    }
    let bad = try XCTUnwrap(copy(.unchecked))
    XCTAssertFalse(bad.report.isClean)
    XCTAssertFalse(bad.report.sameImage)
    XCTAssertFalse(
      bad.report.kinds(.lost).isEmpty
    )
    let good = try XCTUnwrap(copy(.copy))
    XCTAssertTrue(good.report.isClean)
  }
}

extension Session {
  /// Whether nothing's picked yet.
  var isAtStart: Bool {
    guard case .start = stage else {
      return false
    }
    return true
  }

  /// The stage's problem, if any.
  var problem: Problem? {
    guard case .problem(let problem) = stage
    else { return nil }
    return problem
  }

  /// The stage's photo, if any.
  var photo: Photo? {
    guard case .photo(let photo) = stage
    else { return nil }
    return photo
  }

  /// The stage's copy, if any.
  var copy: Copy? {
    guard case .copy(_, let copy) = stage
    else { return nil }
    return copy
  }
}

/// Gives fixed bytes, as Photos would.
private struct Source: PhotoSource {
  let data: Data?

  func photoData() -> Data? { data }
}

/// Can't save anything.
private struct FailingStore: CopyStore {
  func save(_: [UInt8]) throws -> URL {
    throw CocoaError(.fileWriteOutOfSpace)
  }

  func clear() {
    // Nothing saved.
  }
}

/// Says it saved, but the file is gone.
private struct LosingStore: CopyStore {
  func save(_: [UInt8]) -> URL {
    URL(filePath: "/nonexistent/copy.jpg")
  }

  func clear() {
    // Nothing saved.
  }
}
