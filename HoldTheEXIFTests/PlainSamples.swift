@testable import HoldTheEXIF

/// The samples with nothing to remove.
/// Only tests use them, so they are kept
/// out of the app.
extension SamplePhoto {
  /// A 48 × 32 PNG of the sample picture
  /// (sky, grass and a red square), with
  /// only its header and pixels.
  static var plainPNG: [UInt8] {
    PNGFile(chunks: [pngHeader, pngPixels])
      .bytes
  }

  /// The sample video's picture with no
  /// metadata, times or turn.
  static var plainVideo: [UInt8] {
    video(tagged: false)
  }
}
