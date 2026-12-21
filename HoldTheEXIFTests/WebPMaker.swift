import Foundation
@testable import HoldTheEXIF

/// Made-up WebPs for tests: no real
/// person's photo or data.
enum WebPMaker {
  typealias Chunk = WebPFile.Chunk

  /// A 48 × 32 lossless WebP of the same
  /// picture as the other samples, as
  /// libwebp writes it: its pixels alone.
  static let plain: [UInt8] = {
    let text = [
      "UklGRjQAAABXRUJQVlA4TCgAAAAvL8AHAJQJ",
      "iIjAibRt7My/gLk739kPkY+y3v8JKGihatT/",
      "0EvSDCpZ",
    ]
    .joined()
    let data = Data(base64Encoded: text)
    return data.map { [UInt8]($0) } ?? []
  }()

  /// `plain`'s pixels.
  static var pixels: Chunk {
    let file = try? WebPFile(bytes: plain)
    return file?.chunks.first
      ?? Chunk(type: "VP8L", data: [])
  }

  /// An extended header for a 48 × 32
  /// picture, with `flags`.
  static func header(
    _ flags: UInt8
  ) -> Chunk {
    Chunk(
      type: "VP8X",
      data: [flags, 0, 0, 0, 47, 0, 0]
        + [31, 0, 0]
    )
  }

  /// `plain` with every kind of metadata
  /// a WebP holds: EXIF (the JPEG
  /// sample's, turned 90°), XMP, another
  /// app's chunk and bytes after its end.
  static var tagged: [UInt8] {
    WebPFile(
      chunks: [
        // EXIF and XMP.
        header(0x0C),
        pixels,
        Chunk(
          type: "EXIF",
          data: Array(
            SamplePhoto.exif.dropFirst(6)
          )
        ),
        Chunk(
          type: "XMP ",
          data: SamplePhoto.xmpPacket
        ),
        Chunk(
          type: "note",
          data: Array("Private".utf8)
        ),
      ],
      trailer: Array("More data".utf8)
    )
    .bytes
  }
}
