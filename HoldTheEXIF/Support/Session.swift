import Foundation
import Observation
import PhotosUI
import SwiftUI

/// A photo the user picked, as supplied.
struct Photo {
  let bytes: [UInt8]
  /// Its file name, when picked in Files.
  let name: String?
  let inspection: Inspection
}

/// A clean copy, saved and reopened.
struct Copy {
  /// Where it's saved, to share.
  let url: URL
  /// Its bytes as read back from `url`.
  let bytes: [UInt8]
  /// How it compares with the photo.
  let report: Report
}

/// Where the app is.
enum Stage {
  /// No photo yet.
  case start
  /// A photo inspected.
  case photo(Photo)
  /// A copy made and checked.
  case copy(Photo, Copy)
  /// Something went wrong.
  case problem(Problem)
}

/// A clean copy as saved, before it's
/// checked.
struct Saved {
  let url: URL
  /// Its bytes as read back from `url`.
  let bytes: [UInt8]
}

/// What the Files picker gave back.
enum FilePick: Sendable {
  case file(URL)
  case cancelled
  case failed

  init(_ result: Result<URL, any Error>) {
    switch result {
    case .success(let url):
      self = .file(url)
    case .failure(let error):
      let code = (error as? CocoaError)?.code
      self = code == .userCancelled
        ? .cancelled : .failed
    }
  }
}

/// Something that gives a photo's bytes,
/// such as an item picked in Photos.
protocol PhotoSource: Sendable {
  func photoData() async throws -> Data?
}

extension PhotosPickerItem: PhotoSource {
  /// The photo as Photos supplies it (the
  /// picker asks for the current encoding,
  /// so it isn't converted).
  func photoData() async throws -> Data? {
    try await loadTransferable(
      type: Data.self
    )
  }
}

/// The app's one flow: pick a photo, see
/// what it carries, make a clean copy,
/// check it, share it. Everything happens
/// on the device; nothing is logged.
@MainActor
@Observable
final class Session {
  private(set) var stage: Stage
  /// Whether the Files picker is showing.
  var isChoosingFile = false
  /// The latest pick opening, or copy being
  /// made, if any.
  private(set) var working:
    Task<Void, Never>?
  /// Counts picks, copies and Start Over:
  /// work shows its result only if nothing
  /// newer came since.
  private(set) var request = 0
  private let store: any CopyStore

  init(
    stage: Stage = .start,
    store: any CopyStore = Exports()
  ) {
    self.stage = stage
    self.store = store
  }

  /// The Photos picker's selection:
  /// picking a photo loads it.
  var photoItem: PhotosPickerItem? {
    didSet { choose(photoItem) }
  }

  /// Loads a photo picked in Photos (none:
  /// the picker was closed).
  func choose(_ item: PhotosPickerItem?) {
    forget()
    guard let item else {
      return
    }
    let mine = request
    working = Task {
      await load(from: item, request: mine)
    }
  }

  /// Opens the photo `source` gives, unless
  /// something newer than `request` came.
  func load(
    from source: some PhotoSource,
    request mine: Int
  ) async {
    let data = try? await source.photoData()
    await open(
      data.map { [UInt8]($0) },
      name: nil,
      request: mine
    )
  }

  /// Drops work still running.
  private func forget() {
    working?.cancel()
    working = nil
    request += 1
  }

  /// Shows `next`, unless something newer
  /// than `mine` came.
  private func show(
    _ next: Stage,
    request mine: Int
  ) {
    guard mine == request else {
      return
    }
    stage = next
  }

  /// The Files picker's result.
  nonisolated func importFile(
    _ result: Result<URL, any Error>
  ) {
    let pick = FilePick(result)
    Task { @MainActor in
      self.receive(pick)
    }
  }

  /// Opens a file picked in Files.
  func receive(_ pick: FilePick) {
    switch pick {
    case .cancelled:
      return
    case .failed:
      forget()
      stage = .problem(.unreadable)
    case .file(let url):
      forget()
      let mine = request
      working = Task {
        await open(url, request: mine)
      }
    }
  }

  /// Reads and opens the file at `url`.
  private func open(
    _ url: URL,
    request mine: Int
  ) async {
    switch await Self.read(url) {
    case .success(let bytes):
      let name = url.lastPathComponent
      await open(
        bytes, name: name, request: mine
      )
    case .failure(let problem):
      show(.problem(problem), request: mine)
    }
  }

  /// Inspects `bytes` (none: they couldn't
  /// be read), away from the main actor.
  func open(
    _ bytes: [UInt8]?,
    name: String?,
    request mine: Int
  ) async {
    guard let bytes else {
      show(
        .problem(.unreadable),
        request: mine
      )
      return
    }
    let checked = await Self.check(bytes)
    let next = Self.opened(
      bytes, name: name, checked
    )
    show(next, request: mine)
  }

  /// The stage for `bytes`, once checked.
  static func opened(
    _ bytes: [UInt8],
    name: String?,
    _ checked: Result<Inspection, Problem>
  ) -> Stage {
    switch checked {
    case .success(let inspection):
      .photo(Photo(
        bytes: bytes,
        name: name,
        inspection: inspection
      ))
    case .failure(let problem):
      .problem(problem)
    }
  }

  /// Makes a clean copy of the photo, saves
  /// it, reads the saved file back and
  /// compares it with the photo.
  func clean() {
    guard case .photo(let photo) = stage
    else { return }
    forget()
    let mine = request
    working = Task {
      await copy(photo, request: mine)
    }
  }

  private func copy(
    _ photo: Photo,
    request mine: Int
  ) async {
    guard mine == request else {
      return
    }
    let saved = Self.save(photo, in: store)
    let checked = await Self.check(
      saved?.bytes ?? []
    )
    show(
      Self.compare(photo, saved, checked),
      request: mine
    )
  }

  /// Saves a clean copy of `photo` in
  /// `store`, replacing any other, and
  /// reads it back (nil: not saved).
  static func save(
    _ photo: Photo,
    in store: any CopyStore
  ) -> Saved? {
    store.clear()
    let bytes = Cleaner.clean(
      photo.inspection.file
    )
    .bytes
    guard let url = try? store.save(bytes)
    else { return nil }
    let back = try? Data(contentsOf: url)
    return Saved(
      url: url,
      bytes: back.map { [UInt8]($0) } ?? []
    )
  }

  /// The stage for a copy of `photo`, once
  /// `saved` is checked.
  static func compare(
    _ photo: Photo,
    _ saved: Saved?,
    _ checked: Result<Inspection, Problem>
  ) -> Stage {
    guard let saved else {
      return .problem(.notSaved)
    }
    guard case .success(let after) = checked
    else { return .problem(.unchecked) }
    let report = Report(
      before: photo.inspection,
      after: after
    )
    return .copy(photo, Copy(
      url: saved.url,
      bytes: saved.bytes,
      report: report
    ))
  }

  /// `bytes` inspected, if they're a JPEG
  /// with a picture ImageIO can draw. Runs
  /// away from the main actor.
  @concurrent
  nonisolated static func check(
    _ bytes: [UInt8]
  ) async -> Result<Inspection, Problem> {
    Opening.inspect(bytes).flatMap {
      Picture.decodes(bytes)
        ? .success($0) : .failure(.damaged)
    }
  }

  /// Back to the start; saved copies are
  /// deleted.
  func startOver() {
    store.clear()
    // Clearing it drops work still
    // running (`choose`).
    photoItem = nil
    stage = .start
  }

  /// The file at `url` (picked in Files),
  /// if it's small enough to open. Runs
  /// away from the main actor.
  @concurrent
  nonisolated static func read(
    _ url: URL
  ) async -> Result<[UInt8], Problem> {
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
