@testable import HoldTheEXIF
import XCTest

/// A photo's one-line summary, and which
/// kinds are sensitive.
final class SummaryTests: XCTestCase {
  private typealias Chunk = PNGFile.Chunk

  /// How many kinds a copy removes, and
  /// whether the location is one.
  func testCountsWhatACopyRemoves() throws {
    let tagged = try Opening.inspect(
      SamplePhoto.tagged
    )
    .get()
    let count = tagged.findings
      .filter { !$0.kind.isKept }
      .count
    XCTAssertGreaterThan(count, 1)
    XCTAssertEqual(
      tagged.summary,
      """
      \(count) kinds of hidden data, \
      including location
      """
    )
    let one = try PNGMaker.png([
      PNGMaker.text(
        "tEXt", "Software", Array("Pen".utf8)
      ),
    ])
    XCTAssertEqual(
      Inspection(png: one).summary,
      "1 kind of hidden data"
    )
  }

  /// Without a location, it still says
  /// when something sensitive is there.
  func testSaysWhenSomeIsSensitive() throws {
    let dated = try PNGMaker.png([
      PNGMaker.text(
        "tEXt",
        "Creation Time",
        Array("2026-01-15".utf8)
      ),
    ])
    XCTAssertEqual(
      Inspection(png: dated).summary,
      "1 kind of sensitive hidden data"
    )
  }

  /// Nothing found, or only what's kept:
  /// no summary.
  func testSaysNothingOfWhatIsKept() throws {
    let plain = try Opening.inspect(
      SamplePhoto.plain
    )
    .get()
    XCTAssertNil(plain.summary)
    let profile = Chunk(
      type: "iCCP",
      data: Array("Display\0\0".utf8)
        + [1, 2]
    )
    let kept = try PNGMaker.png([profile])
    XCTAssertEqual(
      Inspection(png: kept).findings
        .map(\.kind),
      [.colorProfile]
    )
    XCTAssertNil(
      Inspection(png: kept).summary
    )
  }

  func testKnowsWhatIsSensitive() {
    XCTAssertEqual(
      Kind.allCases.filter(\.isSensitive),
      [
        .location, .date, .identity,
        .thumbnail,
      ]
    )
  }
}
