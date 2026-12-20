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

/// Something that gives a photo, such as
/// an item picked in Photos (none: it has
/// no photo). It throws a `Problem` to say
/// why it couldn't give one.
protocol PhotoSource: Sendable {
  func photo() async throws -> Picked?
}

extension PhotosPickerItem: PhotoSource {
  /// The photo as Photos supplies it (the
  /// picker asks for the current encoding,
  /// so it isn't converted); a Live
  /// Photo's still alone.
  func photo() async throws -> Picked? {
    let types = supportedContentTypes
    return try await loadTransferable(
      type: Data.self
    ).map { Picked($0, types: types) }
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
