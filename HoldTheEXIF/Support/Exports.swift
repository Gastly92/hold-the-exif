import Foundation

/// Where clean copies are saved before
/// they're shared.
protocol CopyStore: Sendable {
  /// Saves `bytes` (with a `number`, as
  /// one of several) and says where. Throws
  /// `Problem.noSpace` if storage is short.
  func save(
    _ bytes: [UInt8],
    number: Int?
  ) throws -> URL
  /// Saves a copy of the file at `url`,
  /// named `name`, and says where. Throws
  /// `Problem.noSpace` if storage is short.
  func copy(
    _ url: URL,
    named name: String
  ) throws -> URL
  /// Deletes every copy saved.
  func clear()
}

/// Copies in the app's own temporary
/// folder, each in a folder of its own so
/// names never clash. They're deleted when
/// the next copy is made, on Start Over,
/// and at launch: never while a share or
/// save may still be reading one.
struct Exports: CopyStore {
  let folder: URL
  /// The free storage, in bytes, if known:
  /// a copy that wouldn't fit isn't begun
  /// (`Storage.check`).
  let free: @Sendable () -> Int?
  /// Called after each video block lands.
  let wrote: (@Sendable (URL) -> Void)?

  init(
    folder: URL = FileManager.default
      .temporaryDirectory
      .appending(path: "Copies"),
    free: @escaping @Sendable () -> Int? = {
      Storage.free()
    },
    wrote: (@Sendable (URL) -> Void)? = nil
  ) {
    self.folder = folder
    self.free = free
    self.wrote = wrote
  }

  /// A copy's file name: neutral, as the
  /// photo's own name can say where or who
  /// it is, numbered as one of several,
  /// with its type's extension.
  static func fileName(
    _ bytes: [UInt8],
    number: Int? = nil
  ) -> String {
    let types: [FileKind: String] = [
      .heic: "heic", .png: "png",
      .webp: "webp",
    ]
    let name = number.map { "Photo \($0)" }
    let type = types[FileKind(bytes)]
      ?? "jpg"
    return "\(name ?? "Photo").\(type)"
  }

  /// A video copy's file name, the same
  /// way.
  static func videoName(
    _ file: VideoFile,
    number: Int?
  ) -> String {
    let name = number.map { "Video \($0)" }
    let type = file.isQuickTime
      ? "mov" : "mp4"
    return "\(name ?? "Video").\(type)"
  }

  func save(
    _ bytes: [UInt8],
    number: Int?
  ) throws -> URL {
    try Storage.check(
      bytes.count, free: free()
    )
    let file = try place(
      Self.fileName(bytes, number: number)
    )
    try Data(bytes).write(
      to: file, options: .atomic
    )
    return file
  }

  func copy(
    _ url: URL,
    named name: String
  ) throws -> URL {
    let size = try url.resourceValues(
      forKeys: [.fileSizeKey]
    ).fileSize
    try Storage.check(
      size ?? 0, free: free()
    )
    let file = try place(name)
    do {
      try stream(url, to: file)
      return file
    } catch {
      try? FileManager.default.removeItem(
        at: file.deletingLastPathComponent()
      )
      throw error
    }
  }

  /// Yield to cancellation between blocks
  /// so a new export needn't wait for the
  /// whole video. Only the finished file
  /// goes to the metadata writer.
  private func stream(
    _ url: URL, to file: URL
  ) throws {
    try Task.checkCancellation()
    let input = try FileHandle(
      forReadingFrom: url
    )
    defer { try? input.close() }
    try Data().write(to: file)
    let output = try FileHandle(
      forWritingTo: file
    )
    defer { try? output.close() }
    while let data = try input.read(
      upToCount: 1 << 20
    ), !data.isEmpty {
      try Task.checkCancellation()
      try output.write(contentsOf: data)
      wrote?(file)
      try Task.checkCancellation()
    }
  }

  /// Where a copy named `name` goes: in a
  /// new folder of its own.
  private func place(
    _ name: String
  ) throws -> URL {
    let place = folder.appending(
      path: UUID().uuidString
    )
    try FileManager.default.createDirectory(
      at: place,
      withIntermediateDirectories: true
    )
    return place.appending(path: name)
  }

  func clear() {
    try? FileManager.default
      .removeItem(at: folder)
  }
}
