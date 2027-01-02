import Foundation

/// The video being worked on, kept in the
/// app's temporary folder: the file Photos
/// or another app hands over is deleted
/// once read, and a file picked in Files
/// may be reachable only for a moment.
/// Each pick is kept apart, so a late one
/// can't touch the video on screen; the
/// session deletes the others once one
/// opens, on Start Over and at launch.
enum Videos {
  /// Where the videos are kept.
  static let folder = FileManager.default
    .temporaryDirectory
    .appending(path: "Videos")
  /// Zeros written at a time.
  private static let block = 1 << 20

  /// A copy of the video at `url`, with its
  /// name, in a folder of its own; refused
  /// before copying if it's bigger than
  /// `limit` (`Problem.videoTooLarge`), or
  /// if `free` bytes of storage can't hold
  /// it twice, as its clean copy is as big
  /// (`Problem.noSpace`).
  static func keep(
    _ url: URL,
    in folder: URL = folder,
    limit: Int = Opening.videoLimit,
    free: Int? = Storage.free()
  ) throws -> URL {
    let size = try url.resourceValues(
      forKeys: [.fileSizeKey]
    ).fileSize ?? 0
    guard size <= limit else {
      throw Problem.videoTooLarge
    }
    try Storage.check(size * 2, free: free)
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

  /// The video at `url` kept, or why not.
  static func kept(
    _ url: URL
  ) -> Result<URL, Problem> {
    do {
      return .success(try keep(url))
    } catch {
      return .failure(
        error as? Problem ?? .unreadable
      )
    }
  }

  /// Deletes every video kept but the one
  /// at `url`, if any.
  static func clear(
    keeping url: URL? = nil,
    in folder: URL = folder
  ) {
    let manager = FileManager.default
    let all = try? manager
      .contentsOfDirectory(
        at: folder,
        includingPropertiesForKeys: nil
      )
    let mine = url?
      .deletingLastPathComponent()
      .lastPathComponent
    for place in all ?? []
    where place.lastPathComponent != mine {
      try? manager.removeItem(at: place)
    }
  }

  /// Deletes the video kept at `url` (one
  /// that came too late to be shown); a
  /// file kept elsewhere is left alone.
  static func drop(
    _ url: URL,
    in folder: URL = folder
  ) {
    let place = url
      .deletingLastPathComponent()
    try? FileManager.default.removeItem(
      at: folder.appending(
        path: place.lastPathComponent
      )
    )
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
      try Task.checkCancellation()
      try handle.seek(
        toOffset: UInt64(patch.start)
      )
      if let bytes = patch.bytes {
        try handle.write(contentsOf: bytes)
        continue
      }
      var left = patch.count
      while left > 0 {
        try Task.checkCancellation()
        let count = min(left, block)
        try handle.write(
          contentsOf: Data(count: count)
        )
        left -= count
      }
    }
  }
}
