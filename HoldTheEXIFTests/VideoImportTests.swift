import CoreTransferable
@testable import HoldTheEXIF
import SwiftUI
import UniformTypeIdentifiers
import XCTest

/// Importing videos: refused before
/// they're copied when too big, and a late
/// one never touching the one on screen.
@MainActor
final class VideoImportTests: XCTestCase {
  private let folder = FileManager.default
    .temporaryDirectory
    .appending(path: UUID().uuidString)

  private var exports: Exports {
    Exports(
      folder: folder.appending(path: "Out")
    )
  }

  override func tearDown() {
    try? FileManager.default
      .removeItem(at: folder)
    Videos.clear()
  }

  /// A file named `name` holding `bytes`.
  private func file(
    _ bytes: [UInt8],
    named name: String = "Trip.mov"
  ) throws -> URL {
    try FileManager.default.createDirectory(
      at: folder,
      withIntermediateDirectories: true
    )
    let url = folder.appending(path: name)
    try Data(bytes).write(to: url)
    return url
  }

  /// A video over the limit is refused
  /// before it's copied.
  func testRefusesAHugeVideo() async throws {
    let plain = SamplePhoto.plainVideo
    let url = try file(plain)
    let handle = try FileHandle(
      forWritingTo: url
    )
    try handle.truncate(
      atOffset: UInt64(
        Opening.videoLimit + 1
      )
    )
    try handle.close()
    let session = Session(store: exports)
    session.receive(.files([url]))
    await session.working?.value
    XCTAssertEqual(
      session.problem, .videoTooLarge
    )
    let kept = try? FileManager.default
      .contentsOfDirectory(
        at: Videos.folder,
        includingPropertiesForKeys: nil
      )
    XCTAssertEqual(kept ?? [], [])
  }

  /// A batch's Photos video that arrives
  /// after Start Over is deleted.
  func testDropsALateBatchVideo()
    async throws {
    let gate = Gate()
    let late = try file(
      SamplePhoto.plainVideo, named: "A.mov"
    )
    let slow = Slow(movie: late, gate: gate)
    let session = Session(store: exports)
    session.clean([slow, slow])
    let batch = session.working
    await gate.reached()
    session.startOver()
    await gate.open()
    await batch?.value
    XCTAssertTrue(session.isAtStart)
    let kept = try? FileManager.default
      .contentsOfDirectory(
        at: Videos.folder,
        includingPropertiesForKeys: nil
      )
    XCTAssertEqual(kept ?? [], [])
  }

  /// Photos hands over a movie's file,
  /// which is kept before it's deleted.
  func testKeepsAMovieFromPhotos()
    async throws {
    let plain = SamplePhoto.plainVideo
    let url = try file(plain)
    let provider = NSItemProvider()
    provider.registerFileRepresentation(
      for: .quickTimeMovie
    ) { done in
      done(url, false, nil)
      return nil
    }
    let loaded = expectation(
      description: "loaded"
    )
    _ = provider.loadTransferable(
      type: PickedMovie.self
    ) { @Sendable result in
      let kept = try? result.get().url
      let path = kept?.path(
        percentEncoded: false
      )
      let home = Videos.folder.path(
        percentEncoded: false
      )
      XCTAssertEqual(
        path?.hasPrefix(home), true
      )
      loaded.fulfill()
    }
    await fulfillment(
      of: [loaded], timeout: 10
    )
  }

  /// A Photos video that arrives after a
  /// newer pick opened leaves that one be,
  /// and its own copy is deleted.
  func testIgnoresALateVideo() async throws {
    let gate = Gate()
    let late = try file(
      SamplePhoto.plainVideo, named: "A.mov"
    )
    let slow = Slow(movie: late, gate: gate)
    let session = Session(store: exports)
    session.choose(slow)
    let first = session.working
    await gate.reached()
    let newer = try file(
      SamplePhoto.taggedVideo, named: "B.mov"
    )
    session.receive(.files([newer]))
    await session.working?.value
    await gate.open()
    await first?.value
    let shown = try XCTUnwrap(
      session.photo?.inspection
    )
    let url = session.stage.video
    XCTAssertEqual(
      url?.lastPathComponent, "B.mov"
    )
    XCTAssertEqual(shown.kind, .video)
    let all = try FileManager.default
      .contentsOfDirectory(
        at: Videos.folder,
        includingPropertiesForKeys: nil
      )
    XCTAssertEqual(all.count, 1)
    session.clean()
    await session.working?.value
    XCTAssertEqual(
      session.copy?.report.isClean, true
    )
  }
}

/// Holds a load until the test opens it.
private actor Gate {
  private var waiting: CheckedContinuation<
    Void, Never
  >?
  private var arrived: CheckedContinuation<
    Void, Never
  >?
  private var isHere = false

  /// Waits until opened.
  func wait() async {
    isHere = true
    arrived?.resume()
    arrived = nil
    await withCheckedContinuation {
      waiting = $0
    }
  }

  /// Returns once a load is waiting.
  func reached() async {
    guard !isHere else {
      return
    }
    await withCheckedContinuation {
      arrived = $0
    }
  }

  func open() {
    waiting?.resume()
    waiting = nil
  }
}

/// A Photos video that's handed over only
/// once `gate` opens, kept as Photos'
/// would be.
private struct Slow: MediaItem {
  let movie: URL
  let gate: Gate

  var supportedContentTypes: [UTType] {
    [.quickTimeMovie]
  }

  func loadTransferable<T: Transferable>(
    type _: T.Type
  ) async throws -> T? {
    await gate.wait()
    let kept = try Videos.keep(movie)
    return PickedMovie(url: kept) as? T
  }
}
