import Foundation
import ImageIO

/// Whether Apple's decoder (ImageIO) can
/// draw a photo: a check on top of the
/// app's own reading, so a file that reads
/// but can't be shown is never offered.
enum Picture {
  /// Draws the picture at an eighth of its
  /// width and height: every byte of it is
  /// decoded, in a 64th of the memory.
  private static var small: CFDictionary {
    [
      kCGImageSourceSubsampleFactor: 8,
      kCGImageSourceShouldCacheImmediately:
        true,
    ] as CFDictionary
  }

  static func decodes(
    _ bytes: [UInt8]
  ) -> Bool {
    let data = Data(bytes) as CFData
    let source = CGImageSourceCreateWithData(
      data, nil
    )
    let image = source.flatMap {
      CGImageSourceCreateImageAtIndex(
        $0, 0, small
      )
    }
    return image != nil
  }
}
