import Foundation

/// Where clean copies are saved before
/// they're shared.
protocol CopyStore: Sendable {
  /// Saves `bytes` (with a `number`, as
  /// one of several) and says where.
  func save(
    _ bytes: [UInt8],
    number: Int?
  ) throws -> URL
  /// Saves a copy of the file at `url`,
  /// named `name`, and says where.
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

  init(
    folder: URL = FileManager.default
      .temporaryDirectory
      .appending(path: "Copies")
  ) {
    self.folder = folder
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
    let file = try place(name)
    try FileManager.default.copyItem(
      at: url, to: file
    )
    return file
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
