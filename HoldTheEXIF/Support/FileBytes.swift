import Foundation

/// A file's bytes, read a part at a time,
/// so a big video is never read whole.
final class FileBytes: ByteSource {
  let size: Int
  private let handle: FileHandle

  init(_ url: URL) throws {
    handle = try FileHandle(
      forReadingFrom: url
    )
    size = Int(try handle.seekToEnd())
  }

  deinit {
    try? handle.close()
  }

  func read(
    _ range: Range<Int>
  ) throws -> [UInt8] {
    try handle.seek(
      toOffset: UInt64(
        max(range.lowerBound, 0)
      )
    )
    let data = try handle.read(
      upToCount: range.count
    )
    guard let data, data.count == range.count
    else { throw VideoFile.Failure.damaged }
    return [UInt8](data)
  }
}
