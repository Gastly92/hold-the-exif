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

  /// A video is kept apart, by name, and
  /// the one kept before is deleted.
  func testKeepsOneVideo() throws {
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
    let manager = FileManager.default
    XCTAssertFalse(
      manager.fileExists(
        atPath: one.path(
          percentEncoded: false
        )
      )
    )
    Videos.clear(kept)
    XCTAssertFalse(
      manager.fileExists(
        atPath: two.path(
          percentEncoded: false
        )
      )
    )
    XCTAssertEqual(
      Videos.folder.lastPathComponent,
      "Videos"
    )
  }
}
