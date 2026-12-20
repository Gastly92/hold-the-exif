@testable import HoldTheEXIF
import XCTest

/// What a video's metadata says.
final class VideoTagsTests: XCTestCase {
  private typealias Maker = VideoMaker

  private let url = URL(
    filePath: "/tmp/IMG_0044.MOV"
  )

  /// The video `bytes` hold, inspected.
  private func inspect(
    _ bytes: [UInt8]
  ) throws -> Inspection {
    try Opening.opened(
      Memory(bytes: bytes), at: url
    )
  }

  /// What the tagged sample carries.
  private static let tagged: [Finding] =
    [
      Finding(
        kind: .location,
        detail: .place(Coordinate(
          latitude: 48.8567,
          longitude: 2.3508
        ))
      ),
      Finding(
        kind: .date,
        detail: .text(When.shown(
          "2024-05-01T10:00:00+0200"
        ))
      ),
      Finding(
        kind: .camera,
        detail: .text(
          "Apple iPhone 15 Pro"
        )
      ),
      Finding(
        kind: .lens,
        detail: .text(
          "iPhone 15 Pro back camera"
        )
      ),
      Finding(
        kind: .identity,
        detail: .count(1)
      ),
      Finding(
        kind: .software,
        detail: .text("17.4 Lavf60")
      ),
      Finding(
        kind: .xmp,
        detail: .count(1)
      ),
      // The UUID box, a value that isn't
      // text, the track's own metadata
      // box and the timed metadata track.
      Finding(
        kind: .otherData,
        detail: .count(4)
      ),
      Finding(
        kind: .orientation,
        detail: .turned(6)
      ),
    ]

  func testFindsTheTaggedVideosData()
    throws {
    let photo = try inspect(
      SamplePhoto.taggedVideo
    )
    XCTAssertEqual(
      photo.findings, Self.tagged
    )
  }

  /// The header's time alone says when it
  /// was made.
  func testDatesFromTheHeader() throws {
    let file = try VideoFile(
      Memory(bytes: SamplePhoto.taggedVideo)
    )
    XCTAssertEqual(
      file.tags.last,
      VideoFile.Tag(
        key: "made",
        text: "2024-05-01T08:00:00Z"
      )
    )
  }

  func testReadsPlaces() {
    XCTAssertEqual(
      VideoFile.place("-33.86+151.21/"),
      Coordinate(
        latitude: -33.86, longitude: 151.21
      )
    )
    let wrong = ["nowhere", "+91+000/", "+1"]
    for text in wrong {
      XCTAssertNil(VideoFile.place(text))
    }
  }

  func testTellsKindsApart() {
    let kinds: [(String, Kind)] = [
      ("©nam", .comment),
      ("author", .identity),
      ("lens_model", .lens),
      ("make", .camera),
      ("pixel", .otherData),
    ]
    for (key, kind) in kinds {
      XCTAssertEqual(
        VideoFile.kind(
          of: "com.apple.quicktime." + key
        ),
        kind
      )
    }
  }

  /// Items without text or a readable
  /// place, and a keys box cut short, are
  /// still counted.
  func testCountsOddMetadata() throws {
    let place = Array("nowhere".utf8)
    let said = BoxWriter.number(7, 2)
      + Maker.zeros(2) + place
    let user = BoxWriter.box(
      "udta",
      BoxWriter.box("©mak", [0])
        + BoxWriter.box("©xyz", said)
    )
    let keys = BoxWriter.full(
      "keys",
      BoxWriter.number(2, 4)
        + BoxWriter.number(4, 4)
        + BoxWriter.code("mdta")
    )
    let handler = BoxWriter.full(
      "hdlr",
      Maker.zeros(4) + BoxWriter.code("mdta")
        + Maker.zeros(12)
    )
    let meta = BoxWriter.box(
      "meta",
      handler + keys
        + BoxWriter.box("ilst", list)
    )
    let photo = try inspect(
      Maker.file(
        media: [], movie: user + meta
      )
    )
    XCTAssertEqual(
      photo.findings.map(\.detail),
      Array(repeating: .count(1), count: 2)
        + [.count(2)]
    )
    XCTAssertEqual(
      photo.findings.map(\.kind),
      [.location, .camera, .otherData]
    )
  }

  /// Two items numbered 1, each holding
  /// the text "x", with no names for them.
  private var list: [UInt8] {
    let data = BoxWriter.box(
      "data",
      BoxWriter.number(1, 4)
        + Maker.zeros(4) + [0x78]
    )
    let item = BoxWriter.box(
      "\u{0}\u{0}\u{0}\u{1}", data
    )
    return item + item
  }
}
