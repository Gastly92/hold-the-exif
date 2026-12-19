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
      let image = Picture.draw(
        bytes, pixels: found.file.pixels
      )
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
  /// The most pixels a drawing has (about
  /// 1,400 × 1,000).
  static let limit = 1_500_000

  /// The picture drawn at a half, quarter
  /// or eighth of its width and height, so
  /// it has at most `limit` pixels (or
  /// `pixels` / 64): every byte of it is
  /// decoded, in bounded memory. Nil if
  /// it can't be drawn.
  static func draw(
    _ bytes: [UInt8],
    pixels: Int
  ) -> CGImage? {
    let factor = [1, 2, 4].first {
      pixels / ($0 * $0) <= limit
    } ?? 8
    let options = [
      kCGImageSourceSubsampleFactor: factor,
      kCGImageSourceShouldCacheImmediately:
        true,
    ] as CFDictionary
    let data = Data(bytes) as CFData
    let source = CGImageSourceCreateWithData(
      data, nil
    )
    return source.flatMap {
      CGImageSourceCreateImageAtIndex(
        $0, 0, options
      )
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
