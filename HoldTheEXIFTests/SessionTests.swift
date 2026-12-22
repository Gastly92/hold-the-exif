@testable import HoldTheEXIF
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

  func testOpensAPhoto() async throws {
    let session = Session(store: exports)
    await session.open(
      SamplePhoto.tagged,
      name: "A.jpg",
      request: session.request
    )
    let photo = try XCTUnwrap(session.photo)
    XCTAssertEqual(photo.name, "A.jpg")
    XCTAssertTrue(
      photo.inspection.has(.location)
    )
    await session.open(
      nil,
      name: nil,
      request: session.request
    )
    XCTAssertEqual(
      session.problem, .unreadable
    )
    await session.open(
      SamplePhoto.gif,
      name: nil,
      request: session.request
    )
    XCTAssertEqual(
      session.problem,
      .unsupported(.gif)
    )
  }

  /// A JPEG ImageIO can't draw is damaged.
  func testChecksThePicture() async throws {
    let flat = try SamplePhoto.sized(
      width: 0, height: 0
    )
    let checked = await Session.check(flat)
    XCTAssertThrowsError(
      try checked.get()
    ) {
      XCTAssertEqual(
        $0 as? Problem, .damaged
      )
    }
  }

  /// A HEIC copy keeps its picture items
  /// and orientation, and nothing else.
  func testMakesACheckedHEICCopy()
    async throws {
    let session = Session(store: exports)
    await session.open(
      SamplePhoto.taggedHEIC,
      name: nil,
      request: session.request
    )
    let photo = try XCTUnwrap(session.photo)
    XCTAssertEqual(photo.inspection.turn, 6)
    session.clean()
    await session.working?.value
    let copy = try XCTUnwrap(session.copy)
    XCTAssertTrue(copy.report.isClean)
    XCTAssertEqual(
      copy.report.kinds(.kept),
      [.orientation]
    )
    XCTAssertEqual(
      copy.url.lastPathComponent,
      "Photo.heic"
    )
    session.startOver()
    await session.clearing?.value
  }

  /// The copy is saved, read back from disk
  /// and checked; the original is untouched.
  func testMakesACheckedCopy() async throws {
    let session = Session(store: exports)
    let original = SamplePhoto.tagged
    await session.open(
      original,
      name: "A.jpg",
      request: session.request
    )
    session.clean()
    await session.working?.value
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
    XCTAssertLessThan(
      saved.count, original.count
    )
    // Only a photo can be cleaned.
    let done = session.request
    session.clean()
    XCTAssertEqual(session.request, done)
    XCTAssertNotNil(session.copy)
    session.startOver()
    await session.clearing?.value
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

  /// Start Over goes back at once from a
  /// photo, and asks first once there's a
  /// copy to delete.
  func testAsksBeforeDeletingACopy() async {
    let session = Session(store: exports)
    await session.open(
      SamplePhoto.tagged,
      name: nil,
      request: session.request
    )
    session.clean()
    await session.working?.value
    XCTAssertTrue(session.leave())
    XCTAssertNotNil(session.copy)
    session.startOver()
    await session.clearing?.value
    await session.open(
      SamplePhoto.tagged,
      name: nil,
      request: session.request
    )
    XCTAssertFalse(session.leave())
    await session.clearing?.value
    XCTAssertTrue(session.isAtStart)
    XCTAssertTrue(
      Stage.batch([]).holdsCopies
    )
  }

  func testSaysWhenACopyFails() async {
    // The problem after cleaning the
    // sample with `store`.
    func cleaned(
      with store: any CopyStore
    ) async -> Problem? {
      let session = Session(store: store)
      await session.open(
        SamplePhoto.tagged,
        name: nil,
        request: session.request
      )
      session.clean()
      await session.working?.value
      return session.problem
    }
    let failed = await cleaned(
      with: FailingStore()
    )
    XCTAssertEqual(failed, .notSaved)
    let lost = await cleaned(
      with: LosingStore()
    )
    XCTAssertEqual(lost, .unchecked)
  }

  /// Start Over drops a copy still being
  /// made.
  func testDropsAStaleCopy() async {
    let session = Session(store: exports)
    await session.open(
      SamplePhoto.tagged,
      name: nil,
      request: session.request
    )
    session.clean()
    let task = session.working
    session.startOver()
    await task?.value
    await session.clearing?.value
    XCTAssertTrue(session.isAtStart)
    let left = try? FileManager.default
      .contentsOfDirectory(
        atPath: folder.path(
          percentEncoded: false
        )
      )
    XCTAssertEqual(left ?? [], [])
  }

  /// A second tap while a copy is being
  /// made does nothing.
  func testCopiesOnce() async {
    let session = Session(store: exports)
    await session.open(
      SamplePhoto.tagged,
      name: nil,
      request: session.request
    )
    session.clean()
    XCTAssertTrue(session.isCopying)
    let first = session.request
    session.clean()
    XCTAssertEqual(session.request, first)
    await session.working?.value
    XCTAssertFalse(session.isCopying)
    XCTAssertNotNil(session.copy)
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
    let heic = try XCTUnwrap(copy(.heicCopy))
    XCTAssertTrue(heic.report.isClean)
    let live = ScreenID.liveCopy.session(
      store: exports
    ).stage
    guard case let .copy(still, _) = live
    else {
      XCTFail("No copy")
      return
    }
    XCTAssertTrue(still.isLive)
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

  /// Whether a video (or a photo) is
  /// opening.
  func isOpening(video: Bool) -> Bool {
    guard case .opening(let shown) = stage
    else { return false }
    return shown == video
  }

  /// The photos cleaned together, if any.
  var batch: [Cleaned]? {
    guard case .batch(let all) = stage
    else { return nil }
    return all
  }

  /// The stage's copy, if any.
  var copy: Copy? {
    guard case .copy(_, let copy) = stage
    else { return nil }
    return copy
  }
}

/// Can't save anything.
private struct FailingStore: CopyStore {
  func save(
    _: [UInt8], number _: Int?
  ) throws -> URL {
    throw CocoaError(.fileWriteOutOfSpace)
  }

  func copy(
    _: URL, named _: String
  ) throws -> URL {
    throw CocoaError(.fileWriteOutOfSpace)
  }

  func clear() {
    // Nothing saved.
  }
}

/// Says it saved, but the file is gone.
private struct LosingStore: CopyStore {
  func save(
    _: [UInt8], number _: Int?
  ) -> URL {
    URL(filePath: "/nonexistent/copy.jpg")
  }

  func copy(
    _: URL, named _: String
  ) -> URL {
    URL(filePath: "/nonexistent/copy.mov")
  }

  func clear() {
    // Nothing saved.
  }
}
