import Foundation
import ImageIO

/// Whether Apple's decoder (ImageIO) can
/// draw a photo: a check on top of the
/// app's own reading, so a file that reads
/// but can't be shown is never offered.
enum Picture {
  static func decodes(
    _ bytes: [UInt8]
  ) -> Bool {
    let data = Data(bytes) as CFData
    let source = CGImageSourceCreateWithData(
      data, nil
    )
    let now = [
      kCGImageSourceShouldCacheImmediately:
        true,
    ] as CFDictionary
    let image = source.flatMap {
      CGImageSourceCreateImageAtIndex(
        $0, 0, now
      )
    }
    return image != nil
  }
}
