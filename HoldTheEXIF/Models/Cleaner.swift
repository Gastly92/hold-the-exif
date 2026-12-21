import Foundation

/// Makes a copy of a photo without its
/// metadata, losslessly: the segments or
/// items that make up the picture are
/// copied byte for byte, never decoded or
/// re-encoded.
enum Cleaner {
  /// A clean copy of `photo`, as bytes;
  /// none for a video, which is cleaned
  /// in place (`VideoCleaner`).
  static func bytes(
    of photo: Inspection
  ) -> [UInt8] {
    switch photo.source {
    case .jpeg(let file):
      clean(file).bytes
    case .heif(let file):
      clean(file).bytes
    case .png(let file):
      clean(file).bytes
    case .webp(let file):
      clean(file).bytes
    case .video:
      []
    }
  }

  /// `file` with only the segments needed
  /// to show it as it was (`Role.isNeeded`)
  /// and nothing after its end. A turned
  /// photo gets an EXIF segment holding only
  /// its orientation, so it stays upright.
  static func clean(
    _ file: JPEGFile
  ) -> JPEGFile {
    var kept = file.segments
      .filter { Role($0).isNeeded }
      .compactMap(trimmed)
    let turn = Inspection(file: file)
      .exif?.orientation ?? 1
    guard turn != 1 else {
      return JPEGFile(segments: kept)
    }
    let exif = JPEGFile.Segment(
      marker: 0xE1,
      payload: Exif.payload(
        orientation: turn
      )
    )
    // EXIF follows JFIF's header, if any.
    let afterJFIF = kept.first.map {
      Role($0) == .jfif
    } == true
    kept.insert(exif, at: afterJFIF ? 1 : 0)
    return JPEGFile(segments: kept)
  }

  /// A JFIF header without its thumbnail
  /// (ITU T.871: 12 bytes, then the
  /// thumbnail's width, height and
  /// pixels), or nil if it's too short to
  /// be one. Other segments as they are.
  private static func trimmed(
    _ segment: JPEGFile.Segment
  ) -> JPEGFile.Segment? {
    guard Role(segment) == .jfif else {
      return segment
    }
    let head = segment.payload.prefix(12)
    guard segment.payload.count >= 14 else {
      return nil
    }
    return JPEGFile.Segment(
      marker: segment.marker,
      payload: Array(head) + [0, 0]
    )
  }
}
