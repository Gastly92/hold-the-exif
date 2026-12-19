import Foundation
import ImageIO
import SwiftUI

/// A photo's picture, drawn small: enough
/// to preview, at a bounded size.
struct Drawing {
  let image: CGImage
  /// How to turn it to show it upright.
  let orientation: Image.Orientation
}

/// A photo's bytes, inspected and drawn.
struct Checked {
  let inspection: Inspection
  let drawing: Drawing

  /// Bytes checked, or why not.
  typealias Outcome = Result<Self, Problem>

  /// `bytes` inspected, if they're a JPEG
  /// with a picture ImageIO can draw.
  static func of(
    _ bytes: [UInt8]
  ) -> Result<Self, Problem> {
    Opening.inspect(bytes).flatMap { found in
      let image = Picture.draw(bytes)
      guard let image else {
        return .failure(.damaged)
      }
      let turn = found.exif?.orientation ?? 1
      let upright = Picture.orientation(turn)
      let shown = Drawing(
        image: image,
        orientation: upright
      )
      return .success(Self(
        inspection: found,
        drawing: shown
      ))
    }
  }
}

/// Apple's decoder (ImageIO) drawing a
/// photo: a check on top of the app's own
/// reading, so a file that reads but can't
/// be shown is never offered.
enum Picture {
  /// The longest side of a drawing, in
  /// pixels.
  static let side = 1200

  /// ImageIO's option to draw from the
  /// picture itself, never from a thumbnail
  /// stored in the file (its name is too
  /// long to indent).
  private static var fromPicture: CFString {
kCGImageSourceCreateThumbnailFromImageAlways
  }

  /// The picture drawn with its longest
  /// side at most `side` pixels: every byte
  /// of it is decoded, in bounded memory.
  /// Nil if it can't be drawn, or ImageIO
  /// drew it bigger.
  static func draw(
    _ bytes: [UInt8]
  ) -> CGImage? {
    let options: [CFString: Any] = [
      fromPicture: true,
      kCGImageSourceThumbnailMaxPixelSize:
        side,
      kCGImageSourceShouldCacheImmediately:
        true,
    ]
    let data = Data(bytes) as CFData
    let source = CGImageSourceCreateWithData(
      data, nil
    )
    let image = source.flatMap {
      CGImageSourceCreateThumbnailAtIndex(
        $0, 0, options as CFDictionary
      )
    }
    return image.flatMap {
      max($0.width, $0.height) <= side
        ? $0 : nil
    }
  }

  /// How to show a picture with EXIF
  /// orientation `turn` upright (1 to 8;
  /// anything else: as it is).
  static func orientation(
    _ turn: Int
  ) -> Image.Orientation {
    let all: [Image.Orientation] = [
      .up, .upMirrored, .down,
      .downMirrored, .leftMirrored, .right,
      .rightMirrored, .left,
    ]
    return all[safe: turn - 1] ?? .up
  }
}
