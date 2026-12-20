@testable import HoldTheEXIF
import XCTest

/// Cleaning a video in place, and the
/// files it's read from and kept in.
final class VideoCleanerTests: XCTestCase {
  private let folder = FileManager.default
    .temporaryDirectory
    .appending(path: UUID().uuidString)

  override func tearDown() {
    try? FileManager.default
      .removeItem(at: folder)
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

  func testCleansEverythingButTheTurn()
    throws {
    let tagged = SamplePhoto.taggedVideo
    let file = try VideoFile(
      Memory(bytes: tagged)
    )
    let patches = try VideoCleaner.patches(
      file
    )
    // Five metadata boxes (a new type and
    // zeros each), the timed sample, and
    // three headers' times.
    XCTAssertEqual(patches.count, 14)
    XCTAssertEqual(
      patches.map(\.start),
      patches.map(\.start).sorted()
    )
    XCTAssertEqual(
      patches.compactMap(\.bytes),
      Array(
        repeating: BoxWriter.code("free"),
        count: 5
      )
    )
    let url = URL(filePath: "/tmp/a.mov")
    let before = try Opening.opened(
      Memory(bytes: tagged), at: url
    )
    let clean = tagged.patched(patches)
    XCTAssertEqual(clean.count, tagged.count)
    let after = try Opening.opened(
      Memory(bytes: clean), at: url
    )
    XCTAssertEqual(
      after.findings,
      [
        Finding(
          kind: .orientation,
          detail: .turned(6)
        ),
      ]
    )
    let report = Report(
      before: before, after: after
    )
    XCTAssertTrue(report.sameImage)
    XCTAssertTrue(report.isClean)
    // The picture's samples are untouched.
    XCTAssertEqual(
      clean[28..<128], tagged[28..<128]
    )
  }

  /// Metadata in a track's media box is
  /// found and blanked out too, and the
  /// copy still matches.
  func testCleansMediaMetadata() throws {
    let place = Array(
      "+48.8567+002.3508/".utf8
    )
    let bytes = VideoMaker.file(
      media: [1, 2, 3, 4],
      movie: VideoMaker.track(
        VideoMaker.table("stco", [[24]])
          + VideoMaker.table(
            "stsc", [[1, 1, 1]]
          )
          + VideoMaker.sizes(
            each: 4, count: 1
          ),
        extra: Self.located(place)
      )
    )
    let url = URL(filePath: "/tmp/a.mp4")
    let before = try Opening.opened(
      Memory(bytes: bytes), at: url
    )
    XCTAssertEqual(
      before.findings.map(\.kind),
      [.location]
    )
    let clean = try bytes.patched(
      VideoCleaner.patches(
        VideoFile(Memory(bytes: bytes))
      )
    )
    XCTAssertNil(
      Data(clean).range(of: Data(place))
    )
    let after = try Opening.opened(
      Memory(bytes: clean), at: url
    )
    XCTAssertEqual(after.findings, [])
    XCTAssertTrue(
      Report(before: before, after: after)
        .isClean
    )
  }

  /// Apple's metadata box holding `place`
  /// as its one key's value.
  private static func located(
    _ place: [UInt8]
  ) -> [UInt8] {
    let key = Array(
      "com.apple.quicktime.location.ISO6709"
        .utf8
    )
    let keys = BoxWriter.full(
      "keys",
      BoxWriter.number(1, 4)
        + BoxWriter.number(key.count + 8, 4)
        + BoxWriter.code("mdta") + key
    )
    let data = BoxWriter.box(
      "data",
      BoxWriter.number(1, 4)
        + VideoMaker.zeros(4) + place
    )
    let item = BoxWriter.box(
      "\u{0}\u{0}\u{0}\u{1}", data
    )
    let handler = BoxWriter.full(
      "hdlr",
      VideoMaker.zeros(4)
        + BoxWriter.code("mdta")
        + VideoMaker.zeros(12)
    )
    return BoxWriter.box(
      "meta",
      handler + keys
        + BoxWriter.box("ilst", item)
    )
  }

  /// A plain video only has its (empty)
  /// times set to 0.
  func testLeavesAPlainVideo() throws {
    let plain = SamplePhoto.plainVideo
    let patches = try VideoCleaner.patches(
      VideoFile(Memory(bytes: plain))
    )
    XCTAssertEqual(patches.count, 3)
    XCTAssertEqual(
      plain.patched(patches), plain
    )
    let photo = try Opening.opened(
      Memory(bytes: plain),
      at: URL(filePath: "/tmp/a.mov")
    )
    XCTAssertEqual(
      Cleaner.bytes(of: photo), []
    )
  }

  func testWritesPatchesInPlace() throws {
    let tagged = SamplePhoto.taggedVideo
    let url = try file(tagged)
    let patches = try VideoCleaner.patches(
      VideoFile(Memory(bytes: tagged))
    )
    try Videos.apply(patches, to: url)
    XCTAssertEqual(
      try Data(contentsOf: url),
      Data(tagged.patched(patches))
    )
    let missing = folder.appending(
      path: "None"
    )
    XCTAssertThrowsError(
      try Videos.apply(patches, to: missing)
    )
  }

  func testReadsFilesInParts() throws {
    let url = try file([1, 2, 3, 4])
    let source = try FileBytes(url)
    XCTAssertEqual(source.size, 4)
    XCTAssertEqual(
      try source.read(1..<3), [2, 3]
    )
    XCTAssertThrowsError(
      try source.read(2..<9)
    )
    XCTAssertThrowsError(
      try FileBytes(
        folder.appending(path: "None")
      )
    )
  }

  /// Each video is kept apart, by name;
  /// the session deletes all but the one
  /// it shows, or one that came too late.
  func testKeepsVideosApart() throws {
    let kept = folder.appending(path: "Kept")
    let one = try Videos.keep(
      try file([1]), in: kept
    )
    let two = try Videos.keep(
      try file([2], named: "Two.mp4"),
      in: kept
    )
    XCTAssertEqual(
      two.lastPathComponent, "Two.mp4"
    )
    XCTAssertEqual(
      try Data(contentsOf: two), Data([2])
    )
    XCTAssertTrue(exists(one))
    Videos.clear(keeping: two, in: kept)
    XCTAssertFalse(exists(one))
    XCTAssertTrue(exists(two))
    // A file kept elsewhere stays.
    let mine = try file([3])
    Videos.drop(mine, in: kept)
    XCTAssertTrue(exists(mine))
    Videos.drop(two, in: kept)
    XCTAssertFalse(exists(two))
    XCTAssertEqual(
      Videos.folder.lastPathComponent,
      "Videos"
    )
  }

  /// A video too big is refused before
  /// it's copied; one gone, as unreadable.
  func testRefusesBeforeCopying() throws {
    let kept = folder.appending(path: "Kept")
    XCTAssertThrowsError(
      try Videos.keep(
        try file([1, 2]), in: kept, limit: 1
      )
    ) {
      XCTAssertEqual(
        $0 as? Problem, .videoTooLarge
      )
    }
    XCTAssertFalse(exists(kept))
    let gone = Videos.kept(
      folder.appending(path: "None")
    )
    XCTAssertEqual(
      gone, .failure(.unreadable)
    )
  }

  /// Whether there's a file at `url`.
  private func exists(_ url: URL) -> Bool {
    FileManager.default.fileExists(
      atPath: url.path(percentEncoded: false)
    )
  }
}
