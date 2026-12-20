@testable import HoldTheEXIF
import XCTest

/// Telling file types apart, and what the
/// app says when it can't open one.
final class OpeningTests: XCTestCase {
  /// `kind`'s brand in an ISO media file.
  private func media(
    _ brand: String
  ) -> [UInt8] {
    [0, 0, 0, 20] + Array("ftyp".utf8)
      + Array(brand.utf8) + [0, 0, 0, 0]
  }

  func testTellsTypesApart() {
    let cases: [([UInt8], FileKind)] = [
      (SamplePhoto.plain, .jpeg),
      (media("heic"), .heic),
      (media("qt  "), .video),
      (media("crx "), .unknown),
      ([0x89, 0x50, 0x4E, 0x47, 1], .png),
      (Array("GIF89a".utf8), .gif),
      ([0x49, 0x49, 42, 0], .tiff),
      ([0x4D, 0x4D, 0, 42], .tiff),
      (Array("RIFF0000WEBP".utf8), .webp),
      (Array("RIFF0000WAVE".utf8), .unknown),
      ([], .unknown),
    ]
    for (bytes, kind) in cases {
      XCTAssertEqual(FileKind(bytes), kind)
    }
    let names: [FileKind: String] = [
      .jpeg: "JPEG", .heic: "HEIC",
      .png: "PNG", .gif: "GIF",
      .tiff: "TIFF", .webp: "WebP",
    ]
    for (kind, name) in names {
      XCTAssertEqual(kind.name, name)
    }
    XCTAssertNil(FileKind.video.name)
    XCTAssertNil(FileKind.unknown.name)
  }

  func testOpensOnlyWhatItCan() {
    func problem(
      _ bytes: [UInt8]
    ) -> Problem? {
      guard case .failure(let problem) =
        Opening.inspect(bytes)
      else { return nil }
      return problem
    }
    XCTAssertEqual(
      problem(SamplePhoto.png),
      .unsupported(.png)
    )
    XCTAssertEqual(
      problem(media("heic")), .damaged
    )
    XCTAssertEqual(
      problem(SamplePhoto.damaged), .damaged
    )
    let big = [UInt8](
      repeating: 0, count: Opening.limit + 1
    )
    XCTAssertEqual(problem(big), .tooLarge)
    XCTAssertNil(problem(SamplePhoto.plain))
  }

  /// A file that reads as a JPEG but holds
  /// no picture is damaged, not a photo.
  func testNeedsAPicture() throws {
    let plain = try JPEGFile(
      bytes: SamplePhoto.plain
    )
    func damaged(
      _ segments: [JPEGFile.Segment]
    ) -> Bool {
      let file = JPEGFile(segments: segments)
      let bytes = file.bytes
      return Opening.inspect(bytes)
        == .failure(.damaged)
    }
    let parts = plain.segments
    // Start and end of image only.
    XCTAssertTrue(damaged([]))
    // No scan.
    XCTAssertTrue(damaged(parts.filter {
      $0.marker != 0xDA
    }))
    // No frame header.
    XCTAssertTrue(damaged(parts.filter {
      $0.marker != 0xC0
    }))
    // A scan without data.
    let empty = parts.map {
      $0.marker == 0xDA
        ? JPEGFile.Segment(
          marker: 0xDA,
          payload: $0.payload
        )
        : $0
    }
    XCTAssertTrue(damaged(empty))
    XCTAssertFalse(damaged(parts))
  }

  /// A picture with more pixels than the
  /// app checks is too big, whatever its
  /// file size.
  func testRefusesHugePictures() throws {
    let huge = try SamplePhoto.sized(
      width: 20_000, height: 10_000
    )
    XCTAssertEqual(
      Opening.inspect(huge),
      .failure(.tooLarge)
    )
    let iPhone = try SamplePhoto.sized(
      width: 8064, height: 6048
    )
    XCTAssertNoThrow(
      try Opening.inspect(iPhone).get()
    )
    XCTAssertTrue(
      Problem.tooLarge.message.contains(
        "100 megapixels"
      )
    )
    // No frame header: no pixels.
    let none = JPEGFile(segments: [])
    XCTAssertEqual(none.pixels, 0)
  }

  /// Every problem has a title and a
  /// message, and they differ by cause.
  func testExplainsEveryProblem() {
    let all: [Problem] = [
      .unsupported(.png),
      .unsupported(.video),
      .unsupported(.unknown),
      .damaged,
      .tooLarge,
      .unknownPart,
      .livePhoto,
      .withVideo,
      .tooMany,
      .damagedVideo,
      .videoTooLarge,
      .unreadable,
      .notSaved,
      .unchecked,
    ]
    let messages = all.map(\.message)
    XCTAssertEqual(
      Set(messages).count, all.count
    )
    XCTAssertTrue(
      messages[0].contains("PNG")
    )
    XCTAssertTrue(
      Problem.tooLarge.message.contains(
        Opening.limitText
      )
    )
    XCTAssertTrue(
      Problem.videoTooLarge.message
        .contains(Opening.videoLimitText)
    )
    XCTAssertEqual(
      Set(all.map(\.title)).count, 11
    )
  }
}
