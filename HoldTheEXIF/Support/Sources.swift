import Foundation
import PhotosUI
import SwiftUI
import UniformTypeIdentifiers

/// What the Files picker gave back.
enum FilePick: Sendable {
  case files([URL])
  case cancelled
  case failed

  init(_ result: Result<[URL], any Error>) {
    switch result {
    case .success(let urls):
      self = urls.isEmpty
        ? .cancelled : .files(urls)
    case .failure(let error):
      let code = (error as? CocoaError)?.code
      self = code == .userCancelled
        ? .cancelled : .failed
    }
  }
}

/// A photo's bytes, as a source gave them.
struct Picked: Sendable {
  let bytes: [UInt8]
  /// Whether they're a Live Photo's still.
  let isLive: Bool
}

extension Picked {
  /// `data` from an item of `types` (a Live
  /// Photo's include its own).
  init(_ data: Data, types: [UTType]) {
    self.init(
      bytes: [UInt8](data),
      isLive: types.contains(.livePhoto)
    )
  }
}

/// What a source gave: a photo's bytes,
/// or a video kept in the app's folder
/// (`Videos`).
enum Pick {
  case photo(Picked)
  case video(URL)
}

/// Something that gives a photo, such as
/// an item picked in Photos (none: it has
/// no photo). It throws a `Problem` to say
/// why it couldn't give one.
protocol PhotoSource: Sendable {
  func photo() async throws -> Picked?
  /// A photo, or a video from a source
  /// that can give one.
  func pick() async throws -> Pick?
}

extension PhotoSource {
  func pick() async throws -> Pick? {
    try await photo().map(Pick.photo)
  }
}

/// An item picked in Photos: its types,
/// and a way to load it as a type.
/// `PhotosPickerItem` is one; tests make
/// their own.
protocol MediaItem: PhotoSource {
  var supportedContentTypes: [UTType] {
    get
  }

  func loadTransferable<T: Transferable>(
    type: T.Type
  ) async throws -> T?
}

extension MediaItem {
  /// Whether it's a video: a movie, not an
  /// image (a Live Photo is both, and opens
  /// as its still).
  private var isVideo: Bool {
    let types = supportedContentTypes
    let movie = types.contains {
      $0.conforms(to: .movie)
    }
    let image = types.contains {
      $0.conforms(to: .image)
    }
    return movie && !image
  }

  /// The photo as Photos supplies it (the
  /// picker asks for the current encoding,
  /// so it isn't converted); a Live
  /// Photo's still alone. A video is
  /// refused: it's opened on its own.
  func photo() async throws -> Picked? {
    guard !isVideo else {
      throw Problem.unsupported(.video)
    }
    let types = supportedContentTypes
    return try await loadTransferable(
      type: Data.self
    ).map { Picked($0, types: types) }
  }

  /// The photo, or the video kept in the
  /// app's folder.
  func pick() async throws -> Pick? {
    guard isVideo else {
      return try await photo()
        .map(Pick.photo)
    }
    return try await loadTransferable(
      type: PickedMovie.self
    ).map { .video($0.url) }
  }
}

extension PhotosPickerItem: MediaItem {}

/// A video picked in Photos, kept in the
/// app's folder: Photos deletes the file
/// it hands over once it's read.
struct PickedMovie: Transferable {
  let url: URL

  static var transferRepresentation:
    some TransferRepresentation {
    FileRepresentation(
      importedContentType: .movie
    ) {
      Self(url: try Videos.keep($0.file))
    }
  }
}

/// A file picked in Files, one of several.
struct PickedFile: PhotoSource {
  let url: URL

  func photo() async throws -> Picked? {
    let bytes = try await Session.read(url)
      .get()
    return Picked(
      bytes: bytes, isLive: false
    )
  }
}

extension Session {
  /// The file at `url` (picked in Files):
  /// a video, kept in the app's folder, or
  /// a photo's bytes. Runs away from the
  /// main actor.
  @concurrent
  nonisolated static func fetch(
    _ url: URL
  ) async -> Result<Pick, Problem> {
    fetchNow(url)
  }

  /// The same, on this thread.
  nonisolated static func fetchNow(
    _ url: URL
  ) -> Result<Pick, Problem> {
    let scoped = url
      .startAccessingSecurityScopedResource()
    defer { release(url, scoped: scoped) }
    let file = try? FileBytes(url)
    let head = file.flatMap {
      try? $0.read(0..<min($0.size, 12))
    }
    guard FileKind(head ?? []) == .video
    else {
      return readNow(url).map {
        .photo(
          Picked(bytes: $0, isLive: false)
        )
      }
    }
    let kept = try? Videos.keep(url)
    return kept.map { .success(.video($0)) }
      ?? .failure(.unreadable)
  }

  /// The file at `url` (picked in Files),
  /// if it's small enough to open. Runs
  /// away from the main actor.
  @concurrent
  nonisolated static func read(
    _ url: URL
  ) async -> Result<[UInt8], Problem> {
    readNow(url)
  }

  /// The file at `url`, if it's small
  /// enough to open, read on this thread.
  nonisolated static func readNow(
    _ url: URL
  ) -> Result<[UInt8], Problem> {
    let scoped = url
      .startAccessingSecurityScopedResource()
    defer { release(url, scoped: scoped) }
    let size = try? url.resourceValues(
      forKeys: [.fileSizeKey]
    ).fileSize
    guard let size else {
      return .failure(.unreadable)
    }
    guard size <= Opening.limit else {
      return .failure(.tooLarge)
    }
    let data = try? Data(contentsOf: url)
    return data.map { .success([UInt8]($0)) }
      ?? .failure(.unreadable)
  }

  /// Ends access to a file picked in Files,
  /// if it was granted.
  nonisolated static func release(
    _ url: URL,
    scoped: Bool
  ) {
    guard scoped else {
      return
    }
    url.stopAccessingSecurityScopedResource()
  }
}
