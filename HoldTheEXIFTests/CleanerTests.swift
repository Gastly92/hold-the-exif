@testable import HoldTheEXIF
import XCTest

/// Making a clean copy, and checking it.
final class CleanerTests: XCTestCase {
  /// The sample cleaned, written and read
  /// back as bytes.
  private func cleaned(
    _ bytes: [UInt8]
  ) throws -> (Inspection, Inspection) {
    let before = try open(bytes)
    let copy = Cleaner.clean(before.file)
    return (before, try open(copy.bytes))
  }

  private func open(
    _ bytes: [UInt8]
  ) throws -> Inspection {
    try Opening.inspect(bytes).get()
  }

  func testRemovesAllThatsPrivate() throws {
    let (before, after) = try cleaned(
      SamplePhoto.tagged
    )
    XCTAssertEqual(
      after.findings.map(\.kind),
      [.orientation]
    )
    XCTAssertTrue(after.file.trailer.isEmpty)
    XCTAssertEqual(
      after.exif?.entries.count, 1
    )
    let report = Report(
      before: before, after: after
    )
    XCTAssertTrue(report.isClean)
    XCTAssertTrue(report.sameImage)
    XCTAssertEqual(report.kinds(.removed), [
      .location, .date, .camera, .lens,
      .identity, .software, .thumbnail,
      .otherExif, .xmp, .iptc, .comment,
      .trailer,
    ])
    XCTAssertEqual(
      report.kinds(.kept), [.orientation]
    )
    XCTAssertEqual(
      report.kinds(.absent),
      [.otherData, .colorProfile]
    )
  }

  /// An upright photo gets no EXIF at all;
  /// its JFIF header stays first.
  func testUprightPhotoGetsNoExif() throws {
    let (before, after) = try cleaned(
      SamplePhoto.plain
    )
    XCTAssertEqual(after.file, before.file)
    let report = Report(
      before: before, after: after
    )
    XCTAssertTrue(report.isClean)
    XCTAssertEqual(
      report.kinds(.absent), Kind.allCases
    )
  }

  /// Without a JFIF header, the orientation
  /// goes first; color profiles and Adobe's
  /// segment stay as they were.
  func testKeepsWhatTheLookNeeds() throws {
    let plain = try JPEGFile(
      bytes: SamplePhoto.plain
    )
    let profile = JPEGFile.Segment(
      marker: 0xE2,
      payload: Array("ICC_PROFILE".utf8)
        + [0, 1, 1, 9, 9]
    )
    let adobe = JPEGFile.Segment(
      marker: 0xEE,
      payload: Array("Adobe".utf8) + [0, 1]
    )
    let turned = JPEGFile.Segment(
      marker: 0xE1,
      payload: Exif.payload(orientation: 3)
    )
    let file = JPEGFile(
      segments: [turned, profile, adobe]
        + plain.segments.dropFirst()
    )
    let copy = Cleaner.clean(file)
    XCTAssertEqual(
      copy.segments.prefix(3),
      [turned, profile, adobe]
    )
    let report = Report(
      before: Inspection(file: file),
      after: Inspection(file: copy)
    )
    XCTAssertEqual(
      report.kinds(.kept),
      [.orientation, .colorProfile]
    )
    XCTAssertTrue(report.isClean)
  }

  /// A thumbnail inside the JFIF header
  /// itself (ITU T.871) is found and
  /// removed; the header stays. A header
  /// too short to read is dropped.
  func testRemovesJFIFThumbnail() throws {
    let plain = try JPEGFile(
      bytes: SamplePhoto.plain
    )
    let head = Array(
      plain.segments[0].payload.prefix(12)
    )
    // A 1 × 1 thumbnail: its size, then
    // one RGB pixel.
    let thumb = JPEGFile.Segment(
      marker: 0xE0,
      payload: head + [1, 1, 0xFF, 0, 0]
    )
    let parts = plain.segments.dropFirst()
    let file = JPEGFile(
      segments: [thumb] + parts
    )
    let before = try open(file.bytes)
    XCTAssertTrue(before.has(.thumbnail))
    let copy = Cleaner.clean(file)
    XCTAssertEqual(copy, plain)
    let after = try open(copy.bytes)
    XCTAssertFalse(after.has(.thumbnail))
    let report = Report(
      before: before, after: after
    )
    XCTAssertEqual(
      report.kinds(.removed), [.thumbnail]
    )
    XCTAssertTrue(report.isClean)
    // Kept in a copy: never reported clean.
    let kept = Report(
      before: before, after: before
    )
    XCTAssertEqual(
      kept.kinds(.remaining), [.thumbnail]
    )
    let short = JPEGFile.Segment(
      marker: 0xE0,
      payload: Array("JFIF\0".utf8)
    )
    let odd = JPEGFile(
      segments: [short] + parts
    )
    XCTAssertEqual(
      Cleaner.clean(odd).segments,
      Array(parts)
    )
  }

  /// A copy that still holds data, lost a
  /// kept kind, or changed the picture is
  /// never reported clean.
  func testFlagsBadCopies() throws {
    let tagged = try open(SamplePhoto.tagged)
    let plain = try open(SamplePhoto.plain)
    let same = Report(
      before: tagged, after: tagged
    )
    XCTAssertFalse(same.isClean)
    let left = same.kinds(.remaining)
    XCTAssertTrue(left.contains(.location))
    let lost = Report(
      before: tagged, after: plain
    )
    XCTAssertEqual(
      lost.kinds(.lost), [.orientation]
    )
    XCTAssertFalse(lost.isClean)
    let gained = Report(
      before: plain, after: tagged
    )
    XCTAssertEqual(
      gained.kinds(.remaining).last,
      .orientation
    )
    let parts = plain.file.segments
    let other = JPEGFile(
      segments: parts.dropLast()
    )
    let changed = Report(
      before: plain,
      after: Inspection(file: other)
    )
    XCTAssertFalse(changed.sameImage)
    XCTAssertFalse(changed.isClean)
  }
}
