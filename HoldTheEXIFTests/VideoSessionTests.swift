import CoreTransferable
@testable import HoldTheEXIF
import SwiftUI
import UniformTypeIdentifiers
import XCTest

/// Opening a video from Files, Photos or
/// another app, and making its clean copy.
@MainActor
final class VideoSessionTests: XCTestCase {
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

  /// The videos kept.
  private func kept() -> [URL] {
    let all = try? FileManager.default
      .contentsOfDirectory(
        at: Videos.folder,
        includingPropertiesForKeys: nil
      )
    return all ?? []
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

  func testOpensAVideoFromFiles()
    async throws {
    let tagged = SamplePhoto.taggedVideo
    let url = try file(tagged)
    let session = Session(store: exports)
    session.receive(.files([url]))
    XCTAssertTrue(
      session.isOpening(video: true)
    )
    await session.working?.value
    let photo = try XCTUnwrap(session.photo)
    XCTAssertEqual(photo.name, "Trip.mov")
    XCTAssertEqual(photo.size, tagged.count)
    XCTAssertNil(photo.drawing)
    XCTAssertEqual(
      photo.inspection.kind, .video
    )
    session.clean()
    await session.working?.value
    let copy = try XCTUnwrap(session.copy)
    XCTAssertNil(copy.drawing)
    XCTAssertTrue(copy.report.isClean)
    XCTAssertEqual(
      copy.url.lastPathComponent,
      "Video.mov"
    )
    // The original stays as it was.
    XCTAssertEqual(
      try Data(contentsOf: url),
      Data(tagged)
    )
    // While shown, it's kept; Start Over
    // deletes it.
    XCTAssertEqual(kept().count, 1)
    session.startOver()
    XCTAssertEqual(kept(), [])
  }

  /// An MP4's copy is named so.
  func testNamesAnMP4() throws {
    let bytes = VideoMaker.file(
      media: [],
      movie: BoxWriter.full("mvhd", [])
    )
    let url = try file(bytes)
    let photo = try Opening.opened(
      FileBytes(url), at: url
    )
    let made = Exporter.copy(
      of: photo, in: exports
    )
    XCTAssertEqual(
      try made.get().url.lastPathComponent,
      "Video.mp4"
    )
  }

  func testSaysWhenAVideoCantOpen()
    async throws {
    // Starts like a video, then isn't one.
    let broken = Array(
      SamplePhoto.plainVideo.prefix(30)
    )
    let session = Session(store: exports)
    session.receive(
      .files([try file(broken)])
    )
    await session.working?.value
    XCTAssertEqual(
      session.problem, .damagedVideo
    )
    let gone = await Session.inspect(
      video: folder.appending(path: "None")
    )
    XCTAssertEqual(
      gone, .failure(.unreadable)
    )
  }

  func testSaysWhenAVideoCopyFails()
    throws {
    let tagged = SamplePhoto.taggedVideo
    let url = try file(tagged)
    let photo = try Opening.opened(
      FileBytes(url), at: url
    )
    let failed = Exporter.copy(
      of: photo, in: Unwritable()
    )
    XCTAssertEqual(
      problem(failed), .notSaved
    )
    let empty = Exporter.copy(
      of: photo,
      in: Emptying(folder: folder)
    )
    XCTAssertEqual(
      problem(empty), .unchecked
    )
  }

  /// Why `made` has no copy, if it hasn't.
  private func problem(
    _ made: Result<Copy, Problem>
  ) -> Problem? {
    guard case .failure(let problem) = made
    else { return nil }
    return problem
  }

  /// A video picked in Photos opens on
  /// its own; with photos, it's refused.
  func testOpensAVideoFromPhotos()
    async throws {
    let tagged = SamplePhoto.taggedVideo
    let url = try file(tagged)
    let video = Item(
      supportedContentTypes: [
        .quickTimeMovie,
      ],
      movie: url
    )
    let session = Session(store: exports)
    await session.load(
      from: video, request: session.request
    )
    XCTAssertEqual(
      session.photo?.inspection.kind, .video
    )
    XCTAssertNil(session.photo?.name)
    let lost = Item(
      supportedContentTypes: [.mpeg4Movie],
      movie: nil
    )
    await session.load(
      from: lost, request: session.request
    )
    XCTAssertEqual(
      session.problem, .unreadable
    )
    let still = Item(
      supportedContentTypes: [.jpeg],
      movie: nil
    )
    await session.clean(
      [video, still],
      request: session.request
    )
    let all = try XCTUnwrap(session.batch)
    XCTAssertEqual(
      all.map(\.isVideo), [true, false]
    )
    XCTAssertEqual(
      Cleaned.passed(all).count, 2
    )
  }

  /// A video shared on its own opens; two
  /// together are cleaned together.
  func testOpensASharedVideo() async throws {
    let tagged = SamplePhoto.taggedVideo
    let url = try file(tagged)
    let one = movie(url)
    let session = Session(store: exports)
    session.open(
      SharedPhoto(providers: [one])
    )
    XCTAssertTrue(
      session.isOpening(video: true)
    )
    await session.working?.value
    XCTAssertEqual(
      session.photo?.inspection.kind, .video
    )
    session.open(
      SharedPhoto(
        providers: [one, movie(url)]
      )
    )
    await session.working?.value
    XCTAssertEqual(
      session.batch?.map(\.isVideo),
      [true, true]
    )
    session.open(
      SharedPhoto(providers: [movie(nil)])
    )
    await session.working?.value
    XCTAssertEqual(
      session.problem, .unreadable
    )
  }

  /// An item giving `url`'s file as a
  /// movie (none: it fails).
  private func movie(
    _ url: URL?
  ) -> NSItemProvider {
    let provider = NSItemProvider()
    provider.registerFileRepresentation(
      for: .quickTimeMovie
    ) { done in
      let error = url == nil
        ? CocoaError(.fileReadUnknown)
        : nil
      done(url, false, error)
      return nil
    }
    return provider
  }
}

extension VideoSessionTests {
  /// Stop after the first real write,
  /// before the rest of the movie lands.
  func testCancelDuringVideoWrite()
    async throws {
    let first = expectation(
      description: "First block written"
    )
    let resume = DispatchSemaphore(value: 0)
    let block = 1 << 20
    let store = paused(first, resume)
    let session = Session(store: store)
    let bytes = VideoMaker.file(
      media: Array(
        repeating: 0, count: block
      ),
      movie: BoxWriter.full("mvhd", [])
    )
    let url = try file(bytes, named: "A.mp4")
    session.receive(.files([url]))
    await session.working?.value
    session.clean()
    let writing = session.working
    await fulfillment(
      of: [first], timeout: 5
    )
    session.startOver()
    resume.signal()
    await writing?.value
    await session.clearing?.value
    XCTAssertTrue(session.isAtStart)
    XCTAssertNil(session.copy)
    XCTAssertFalse(
      FileManager.default.fileExists(
        atPath: store.folder.path(
          percentEncoded: false
        )
      )
    )
    await session.open(
      SamplePhoto.tagged,
      name: nil,
      request: session.request
    )
    session.clean()
    await session.working?.value
    let copy = try XCTUnwrap(session.copy)
    XCTAssertTrue(copy.report.isClean)
  }

  private func paused(
    _ first: XCTestExpectation,
    _ resume: DispatchSemaphore
  ) -> Exports {
    Exports(folder: exports.folder) { url in
      let size = try? url.resourceValues(
        forKeys: [.fileSizeKey]
      ).fileSize
      XCTAssertEqual(size, 1 << 20)
      first.fulfill()
      let result = resume.wait(
        timeout: .now() + 5
      )
      XCTAssertEqual(result, .success)
    }
  }
}

/// A Photos item of fixed types, giving a
/// photo's bytes or a movie's file.
private struct Item: MediaItem {
  let supportedContentTypes: [UTType]
  let movie: URL?

  func loadTransferable<T: Transferable>(
    type _: T.Type
  ) -> T? {
    guard T.self == PickedMovie.self else {
      return Data(SamplePhoto.plain) as? T
    }
    return movie.map {
      PickedMovie(url: $0)
    } as? T
  }
}

/// Can't copy anything.
private struct Unwritable: CopyStore {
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

/// Copies a video as an empty file.
private struct Emptying: CopyStore {
  let folder: URL

  func save(
    _: [UInt8], number _: Int?
  ) throws -> URL {
    throw CocoaError(.fileWriteOutOfSpace)
  }

  func copy(
    _: URL, named name: String
  ) throws -> URL {
    let url = folder.appending(path: name)
    try Data().write(to: url)
    return url
  }

  func clear() {
    // Nothing saved.
  }
}
