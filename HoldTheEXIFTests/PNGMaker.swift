@testable import HoldTheEXIF

/// PNGs built for tests.
enum PNGMaker {
  /// A PNG of the plain sample's header and
  /// pixels around `extra` chunks.
  static func png(
    _ extra: [PNGFile.Chunk]
  ) throws -> PNGFile {
    let plain = try PNGFile(
      bytes: SamplePhoto.plainPNG
    )
    return PNGFile(
      chunks: [plain.chunks[0]] + extra
        + [plain.chunks[1]]
    )
  }

  /// A text chunk of `type` holding
  /// `data` after its keyword.
  static func text(
    _ type: String,
    _ key: String,
    _ data: [UInt8]
  ) -> PNGFile.Chunk {
    PNGFile.Chunk(
      type: type,
      data: Array(key.utf8) + [0] + data
    )
  }
}
