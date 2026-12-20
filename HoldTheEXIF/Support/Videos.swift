import Foundation

/// The video being worked on, kept in the
/// app's temporary folder: the file Photos
/// or another app hands over is deleted
/// once read, and a file picked in Files
/// may be reachable only for a moment. It's
/// deleted when another is picked, on Start
/// Over and at launch.
enum Videos {
  /// Where the video is kept.
  static let folder = FileManager.default
    .temporaryDirectory
    .appending(path: "Videos")
  /// Zeros written at a time.
  private static let block = 1 << 20

  /// A copy of the video at `url`, with its
  /// name, in a folder of its own; any
  /// other kept is deleted.
  static func keep(
    _ url: URL,
    in folder: URL = folder
  ) throws -> URL {
    clear(folder)
    let place = folder.appending(
      path: UUID().uuidString
    )
    try FileManager.default.createDirectory(
      at: place,
      withIntermediateDirectories: true
    )
    let kept = place.appending(
      path: url.lastPathComponent
    )
    try FileManager.default.copyItem(
      at: url, to: kept
    )
    return kept
  }

  /// Deletes the video kept, if any.
  static func clear(_ folder: URL = folder) {
    try? FileManager.default
      .removeItem(at: folder)
  }

  /// Writes `patches` into the file at
  /// `url`, in place.
  static func apply(
    _ patches: [Patch],
    to url: URL
  ) throws {
    let handle = try FileHandle(
      forUpdating: url
    )
    defer { try? handle.close() }
    for patch in patches {
      try handle.seek(
        toOffset: UInt64(patch.start)
      )
      if let bytes = patch.bytes {
        try handle.write(contentsOf: bytes)
        continue
      }
      var left = patch.count
      while left > 0 {
        let count = min(left, block)
        try handle.write(
          contentsOf: Data(count: count)
        )
        left -= count
      }
    }
  }
}
