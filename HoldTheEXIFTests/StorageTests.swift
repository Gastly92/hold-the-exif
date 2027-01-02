@testable import HoldTheEXIF
import XCTest

/// Free storage, checked before a copy is
/// written: a file that wouldn't fit isn't
/// begun, and a batch, which takes any
/// number, stops there.
@MainActor
final class StorageTests: XCTestCase {
  private let folder = FileManager.default
    .temporaryDirectory
    .appending(path: UUID().uuidString)

  override func tearDown() {
    try? FileManager.default
      .removeItem(at: folder)
    Videos.clear()
  }

  /// Copies saved in `Out`, with `free`
  /// bytes of storage.
  private func exports(
    free: Int?
  ) -> Exports {
    Exports(
      folder: folder.appending(path: "Out")
    ) { free }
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

  /// What `work` throws, as a problem.
  private func problem(
    _ work: () throws -> Void
  ) -> Problem? {
    do {
      try work()
      return nil
    } catch {
      return error as? Problem
    }
  }

  /// iOS says how much is free, and the
  /// simulator has room to spare.
  func testReadsFreeStorage() throws {
    let free = try XCTUnwrap(Storage.free())
    XCTAssertGreaterThan(
      free, Storage.reserve
    )
  }

  /// iOS's count for the user's work wins;
  /// where it gives none, what's free now.
  func testPrefersTheCountForUsers() {
    XCTAssertEqual(
      Storage.free(forUser: 5, now: 3), 5
    )
    XCTAssertEqual(
      Storage.free(forUser: 0, now: 3), 3
    )
    XCTAssertEqual(
      Storage.free(forUser: nil, now: 3), 3
    )
    XCTAssertNil(
      Storage.free(forUser: nil, now: nil)
    )
  }

  /// A file fits only with the reserve
  /// left over; unknown storage refuses
  /// nothing.
  func testKeepsAReserve() {
    let free = Storage.reserve + 10
    XCTAssertNil(problem {
      try Storage.check(10, free: free)
    })
    XCTAssertEqual(
      problem {
        try Storage.check(11, free: free)
      },
      .noSpace
    )
    XCTAssertNil(problem {
      try Storage.check(11, free: nil)
    })
  }

  /// A copy that wouldn't fit isn't begun:
  /// nothing is written.
  func testRefusesCopiesThatDontFit()
    throws {
    let full = exports(free: 0)
    XCTAssertEqual(
      problem {
        _ = try full.save([1], number: nil)
      },
      .noSpace
    )
    let video = try file(
      SamplePhoto.plainVideo, "A.mov"
    )
    XCTAssertEqual(
      problem {
        _ = try full.copy(
          video, named: "Video.mov"
        )
      },
      .noSpace
    )
    XCTAssertFalse(
      FileManager.default.fileExists(
        atPath: full.folder.path(
          percentEncoded: false
        )
      )
    )
  }

  /// A video is kept only if it fits
  /// twice: itself and its clean copy.
  func testKeepsAVideoThatFitsTwice()
    throws {
    let bytes = SamplePhoto.plainVideo
    let video = try file(bytes, "A.mov")
    let kept = folder.appending(path: "Kept")
    let twice = bytes.count * 2
      + Storage.reserve
    XCTAssertEqual(
      problem {
        _ = try Videos.keep(
          video, in: kept, free: twice - 1
        )
      },
      .noSpace
    )
    XCTAssertNoThrow(
      try Videos.keep(
        video, in: kept, free: twice
      )
    )
  }

  /// A photo's copy that doesn't fit says
  /// so, and the photo is kept to try
  /// again.
  func testSaysStorageIsShort() async {
    let session = Session(
      store: exports(free: 0)
    )
    await session.open(
      SamplePhoto.tagged,
      name: nil,
      request: session.request
    )
    session.clean()
    await session.working?.value
    XCTAssertEqual(
      session.problem, .noSpace
    )
    guard case .failed = session.stage
    else {
      XCTFail("Not kept to try again")
      return
    }
  }

  /// A video's copy that doesn't fit says
  /// so too.
  func testSaysStorageIsShortForAVideo()
    async throws {
    let video = try file(
      SamplePhoto.taggedVideo, "A.mov"
    )
    let session = Session(
      store: exports(free: 0)
    )
    session.receive(.files([video]))
    await session.working?.value
    session.clean()
    await session.working?.value
    XCTAssertEqual(
      session.problem, .noSpace
    )
  }

  /// A batch takes any number. Each
  /// photo's copy is kept without its
  /// drawing, which is drawn again from
  /// the file when shown.
  func testCleansAnyNumber() async throws {
    let session = Session(
      store: exports(free: nil)
    )
    let many = Array(
      repeating: Counted(loads: Loads()),
      count: 25
    )
    session.clean(many)
    await session.working?.value
    let all = try XCTUnwrap(session.batch)
    XCTAssertEqual(
      Cleaned.passed(all).count, 25
    )
    let copy = try XCTUnwrap(all[24].copy)
    XCTAssertNil(copy.drawing)
    XCTAssertNotNil(copy.preview)
    // Its file gone: nothing to draw.
    session.startOver()
    await session.clearing?.value
    XCTAssertNil(copy.preview)
  }

  /// A batch stops where storage runs out:
  /// what's done stays, and the rest are
  /// listed without a copy, never read.
  func testStopsABatchWhenFull()
    async throws {
    let store = Filling(
      exports: exports(free: nil), room: 1
    )
    let session = Session(store: store)
    let loads = Loads()
    let photo = Counted(loads: loads)
    let film = Counted(
      loads: loads, isVideo: true
    )
    session.clean(
      [photo, photo, film, photo]
    )
    await session.working?.value
    let all = try XCTUnwrap(session.batch)
    XCTAssertEqual(
      all.map(\.problem),
      [nil, .noSpace, .noSpace, .noSpace]
    )
    XCTAssertEqual(
      all.map(\.number), [1, 2, 3, 4]
    )
    XCTAssertEqual(
      all.map(\.named), [1, 2, 1, 3]
    )
    XCTAssertEqual(
      all.map(\.isVideo),
      [false, false, true, false]
    )
    XCTAssertEqual(
      Cleaned.passed(all).count, 1
    )
    let count = await loads.count
    XCTAssertEqual(count, 2)
  }
}

/// Saves `room` copies, then has no
/// storage left.
private struct Filling: CopyStore {
  let exports: Exports
  let room: Int

  /// Refuses once `room` copies are saved.
  private func check() throws {
    let saved = try? FileManager.default
      .contentsOfDirectory(
        at: exports.folder,
        includingPropertiesForKeys: nil
      )
    guard (saved ?? []).count < room else {
      throw Problem.noSpace
    }
  }

  func save(
    _ bytes: [UInt8], number: Int?
  ) throws -> URL {
    try check()
    return try exports.save(
      bytes, number: number
    )
  }

  func copy(
    _ url: URL, named name: String
  ) throws -> URL {
    try check()
    return try exports.copy(url, named: name)
  }

  func clear() {
    exports.clear()
  }
}

/// Gives the sample photo, counting each
/// time it's read.
private struct Counted: PhotoSource {
  let loads: Loads
  var isVideo = false

  func pick() async -> Pick? {
    await loads.add()
    return .photo(Picked(
      bytes: SamplePhoto.tagged,
      isLive: false
    ))
  }
}

/// Counts the photos read.
private actor Loads {
  private(set) var count = 0

  func add() {
    count += 1
  }
}
