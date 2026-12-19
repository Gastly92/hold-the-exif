@testable import HoldTheEXIF

extension Inspection {
  /// The JPEG read; an empty one for any
  /// other format.
  var file: JPEGFile {
    guard case .jpeg(let file) = source
    else { return JPEGFile(segments: []) }
    return file
  }
}
