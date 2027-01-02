@testable import HoldTheEXIF
import UniformTypeIdentifiers
import XCTest

/// Photos shared from another app, as the
/// Share extension opens them.
@MainActor
final class SharingTests: XCTestCase {
  private let folder = FileManager.default
    .temporaryDirectory
    .appending(path: UUID().uuidString)

  override func tearDown() {
    try? FileManager.default
      .removeItem(at: folder)
  }

  /// A file holding `bytes`.
  private func file(
    _ bytes: [UInt8]
  ) throws -> URL {
    try FileManager.default.createDirectory(
      at: folder,
      withIntermediateDirectories: true
    )
    let url = folder.appending(
      path: UUID().uuidString
    )
    try Data(bytes).write(to: url)
    return url
  }

  /// `provider`, also giving `url`'s file
  /// as `type`.
  private func give(
    _ url: URL?,
    as type: UTType,
    in provider: NSItemProvider =
      NSItemProvider()
  ) -> NSItemProvider {
    provider.registerFileRepresentation(
      for: type
    ) { done in
      let error = url == nil
        ? CocoaError(.fileReadUnknown)
        : nil
      done(url, false, error)
      return nil
    }
    return provider
  }

  /// A session that opened `providers`.
  private func open(
    _ providers: [NSItemProvider]
  ) async -> Session {
    let out = folder.appending(path: "Out")
    let session = Session(
      store: Exports(folder: out)
    )
    session.open(
      SharedPhoto(providers: providers)
    )
    await session.working?.value
    return session
  }

  func testOpensASharedPhoto() async throws {
    let url = try file(SamplePhoto.tagged)
    let jpeg = give(url, as: .jpeg)
    let session = await open([jpeg])
    let photo = try XCTUnwrap(session.photo)
    XCTAssertNil(photo.name)
    XCTAssertFalse(photo.isLive)
    XCTAssertEqual(
      photo.inspection.kind, .jpeg
    )
  }

  /// The items an app shares hold the
  /// photo; an item can hold nothing.
  func testReadsSharedItems() {
    let empty = NSExtensionItem()
    let full = NSExtensionItem()
    let provider = NSItemProvider()
    full.attachments = [provider]
    let shared = SharedPhoto(
      items: [empty, full]
    )
    XCTAssertEqual(
      shared.providers, [provider]
    )
  }

  /// A HEIC also given as JPEG opens as
  /// the HEIC, as the JPEG is a conversion.
  func testPrefersHEIC() async throws {
    let jpeg = try file(SamplePhoto.plain)
    let heic = try file(
      SamplePhoto.taggedHEIC
    )
    let both = give(
      heic,
      as: .heic,
      in: give(jpeg, as: .jpeg)
    )
    let session = await open([both])
    let photo = try XCTUnwrap(session.photo)
    XCTAssertEqual(
      photo.inspection.kind, .heic
    )
  }

  /// Another image opens, to say it isn't
  /// supported.
  func testSaysWhatIsntSupported()
    async throws {
    let url = try file(SamplePhoto.gif)
    let gif = give(url, as: .gif)
    let session = await open([gif])
    XCTAssertEqual(
      session.problem, .unsupported(.gif)
    )
  }

  func testNeedsAnImage() async {
    let text = NSItemProvider()
    text.registerDataRepresentation(
      for: .plainText
    ) { done in
      done(Data("Hello".utf8), nil)
      return nil
    }
    let session = await open([text])
    XCTAssertEqual(
      session.problem, .unreadable
    )
  }

  /// `provider`, also named a Live Photo.
  private func named(
    _ provider: NSItemProvider =
      NSItemProvider()
  ) -> NSItemProvider {
    let type = "com.apple.live-photo"
    provider.registerDataRepresentation(
      forTypeIdentifier: type,
      visibility: .all
    ) { done in
      done(Data(), nil)
      return nil
    }
    return provider
  }

  /// A Live Photo opens as its still,
  /// marked so the copy says the motion is
  /// left out.
  func testOpensALivePhotosStill()
    async throws {
    let url = try file(SamplePhoto.plain)
    let live = named(give(url, as: .jpeg))
    let session = await open([live])
    let photo = try XCTUnwrap(session.photo)
    XCTAssertTrue(photo.isLive)
  }

  /// A Live Photo shared without a still
  /// can't be opened.
  func testNeedsALivePhotosStill() async {
    let session = await open([named()])
    XCTAssertEqual(
      session.problem, .livePhoto
    )
  }

  /// Several photos are cleaned together,
  /// each from its own item.
  func testCleansSeveralPhotos()
    async throws {
    let jpeg = try file(SamplePhoto.tagged)
    let heic = try file(
      SamplePhoto.taggedHEIC
    )
    let paired = give(
      try file([0, 0, 0, 8]),
      as: .quickTimeMovie,
      in: give(heic, as: .heic)
    )
    let session = await open([
      give(jpeg, as: .jpeg), paired,
    ])
    let all = try XCTUnwrap(session.batch)
    XCTAssertEqual(
      all.map(\.isLive), [false, true]
    )
    XCTAssertEqual(
      Cleaned.passed(all).count, 2
    )
  }

  /// Photos shared together are cleaned,
  /// however many.
  func testCleansManySharedPhotos()
    async throws {
    let url = try file(SamplePhoto.plain)
    let many = (1...21).map { _ in
      give(url, as: .jpeg)
    }
    let session = await open(many)
    let all = try XCTUnwrap(session.batch)
    XCTAssertEqual(
      Cleaned.passed(all).count, 21
    )
  }

  /// A photo and a separate video aren't a
  /// Live Photo: both are cleaned.
  func testCleansAPhotoAndAVideo()
    async throws {
    let still = try file(SamplePhoto.plain)
    let movie = try file(
      SamplePhoto.taggedVideo
    )
    let session = await open([
      give(still, as: .jpeg),
      give(movie, as: .quickTimeMovie),
    ])
    let all = try XCTUnwrap(session.batch)
    XCTAssertEqual(
      all.map(\.isVideo), [false, true]
    )
    XCTAssertEqual(
      Cleaned.passed(all).count, 2
    )
  }

  /// One item holding a picture and its
  /// movie is a Live Photo, even unnamed:
  /// its still opens.
  func testOpensAPairedLivePhoto()
    async throws {
    let still = try file(SamplePhoto.plain)
    let movie = try file([0, 0, 0, 8])
    let paired = give(
      movie,
      as: .quickTimeMovie,
      in: give(still, as: .jpeg)
    )
    let session = await open([paired])
    let photo = try XCTUnwrap(session.photo)
    XCTAssertTrue(photo.isLive)
  }

  func testRefusesHugeShares() async throws {
    let url = try file([])
    let handle = try FileHandle(
      forWritingTo: url
    )
    try handle.truncate(
      atOffset: UInt64(Opening.limit + 1)
    )
    try handle.close()
    let session = await open([
      give(url, as: .jpeg),
    ])
    XCTAssertEqual(
      session.problem, .tooLarge
    )
  }

  func testSaysWhenAShareCantBeRead()
    async {
    let session = await open([
      give(nil, as: .jpeg),
    ])
    XCTAssertEqual(
      session.problem, .unreadable
    )
  }

  /// Done closes the Share extension; on
  /// the `shared` screen it starts over.
  func testDone() throws {
    let session = ScreenID.shared.session()
    let done = try XCTUnwrap(
      ScreenID.shared.done
    )
    done(session)
    XCTAssertTrue(session.isAtStart)
    XCTAssertNil(ScreenID.photo.done)
  }
}
