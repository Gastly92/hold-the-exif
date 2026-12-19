import Foundation

/// Where clean copies are saved before
/// they're shared.
protocol CopyStore {
  /// Saves `bytes` as a file named after
  /// `name` (the photo's file name, if
  /// known), and says where.
  func save(
    _ bytes: [UInt8],
    as name: String?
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

  func save(
    _ bytes: [UInt8],
    as name: String?
  ) throws -> URL {
    let place = folder.appending(
      path: UUID().uuidString
    )
    try FileManager.default.createDirectory(
      at: place,
      withIntermediateDirectories: true
    )
    let file = place.appending(
      path: Self.fileName(name)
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

  /// `name` as given, if it's a plain JPEG
  /// file name; otherwise "Photo.jpg".
  static func fileName(
    _ name: String?
  ) -> String {
    let given = name ?? ""
    let plain = !given.contains("/")
      && !given.hasPrefix(".")
    let ext = URL(filePath: given)
      .pathExtension
      .lowercased()
    let jpeg = ["jpg", "jpeg"].contains(ext)
    guard plain, jpeg else {
      return "Photo.jpg"
    }
    return given
  }
}
