@testable import HoldTheEXIF
import SwiftUI
import XCTest

/// Drawing a photo small, upright.
final class PictureTests: XCTestCase {
  /// Only bytes ImageIO can draw make a
  /// drawing; it's turned upright by the
  /// EXIF orientation.
  func testDrawsOnlyPictures() {
    XCTAssertNotNil(
      Picture.draw(
        SamplePhoto.plain, pixels: 1
      )
    )
    XCTAssertNil(
      Picture.draw([1, 2], pixels: 0)
    )
    let turns = (0...9).map(
      Picture.orientation
    )
    XCTAssertEqual(turns, [
      .up, .up, .upMirrored, .down,
      .downMirrored, .leftMirrored, .right,
      .rightMirrored, .left, .up,
    ])
  }
}
