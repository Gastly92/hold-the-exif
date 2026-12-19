import Foundation

/// Where clean copies are saved before
/// they're shared.
protocol CopyStore: Sendable {
  /// Saves `bytes` and says where.
  func save(_ bytes: [UInt8]) throws -> URL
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
  /// it is, with its type's extension.
  static func fileName(
    _ bytes: [UInt8]
  ) -> String {
    FileKind(bytes) == .heic
      ? "Photo.heic" : "Photo.jpg"
  }

  func save(_ bytes: [UInt8]) throws -> URL {
    let place = folder.appending(
      path: UUID().uuidString
    )
    try FileManager.default.createDirectory(
      at: place,
      withIntermediateDirectories: true
    )
    let file = place.appending(
      path: Self.fileName(bytes)
    )
    try Data(bytes).write(
      to: file, options: .atomic
    )
    return file
  }

  func clear() {
    try? FileManager.default
      .removeItem(at: folder)
  }
}
