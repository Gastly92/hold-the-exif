@testable import HoldTheEXIF
import ImageIO
import SwiftUI
import UniformTypeIdentifiers
import XCTest

/// Drawing a photo small, upright.
final class PictureTests: XCTestCase {
  /// A black JPEG `width` × `height`
  /// pixels, written by ImageIO.
  private func jpeg(
    width: Int,
    height: Int
  ) throws -> [UInt8] {
    let context = try XCTUnwrap(
      CGContext(
        data: nil,
        width: width,
        height: height,
        bitsPerComponent: 8,
        bytesPerRow: 0,
        space: CGColorSpaceCreateDeviceRGB(),
        bitmapInfo: CGImageAlphaInfo
          .noneSkipLast.rawValue
      )
    )
    let image = try XCTUnwrap(
      context.makeImage()
    )
    let data = NSMutableData()
    let type = UTType.jpeg.identifier
    let out = try XCTUnwrap(
      CGImageDestinationCreateWithData(
        data, type as CFString, 1, nil
      )
    )
    CGImageDestinationAddImage(
      out, image, nil
    )
    XCTAssertTrue(
      CGImageDestinationFinalize(out)
    )
    return [UInt8](data as Data)
  }

  /// The biggest photo opened (100
  /// megapixels) draws within `side`.
  func testDrawsTheBiggestSmall() throws {
    let bytes = try jpeg(
      width: 10_000, height: 10_000
    )
    let checked = try Checked.of(bytes)
      .get()
    XCTAssertEqual(
      checked.inspection.file.pixels,
      Opening.pixelLimit
    )
    let image = checked.drawing.image
    XCTAssertLessThanOrEqual(
      max(image.width, image.height),
      Picture.side
    )
  }

  /// Only bytes ImageIO can draw make a
  /// drawing; it's turned upright by the
  /// EXIF orientation.
  func testDrawsOnlyPictures() {
    XCTAssertNotNil(
      Picture.draw(SamplePhoto.plain)
    )
    XCTAssertNil(
      Picture.draw([1, 2])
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
