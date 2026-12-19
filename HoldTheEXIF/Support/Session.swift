import Foundation
import Observation
import PhotosUI
import SwiftUI
import UniformTypeIdentifiers

/// A photo the user picked, as supplied.
struct Photo {
  let bytes: [UInt8]
  /// Its file name, when picked in Files.
  let name: String?
  let inspection: Inspection
  /// Its picture, drawn small.
  let drawing: Drawing
  /// Whether it's a Live Photo's still: a
  /// copy leaves the motion out.
  var isLive = false
}

/// A clean copy, saved and reopened.
struct Copy {
  /// Where it's saved, to share.
  let url: URL
  /// Its bytes as read back from `url`.
  let bytes: [UInt8]
  /// How it compares with the photo.
  let report: Report
  /// Its picture, drawn small.
  let drawing: Drawing
}

/// Where the app is.
enum Stage {
  /// No photo yet.
  case start
  /// A photo being opened.
  case opening
  /// A photo inspected.
  case photo(Photo)
  /// A copy made and checked.
  case copy(Photo, Copy)
  /// Something went wrong.
  case problem(Problem)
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
  /// Whether a copy is being made.
  private(set) var isCopying = false
  /// Start Over deleting copies: apart
  /// from `working`, so a pick doesn't
  /// cancel it.
  private(set) var clearing:
    Task<Void, Never>?
  private let exporter: Exporter

  init(
    stage: Stage = .start,
    store: any CopyStore = Exports()
  ) {
    self.stage = stage
    exporter = Exporter(store: store)
  }

  /// The Photos picker's selection:
  /// picking a photo loads it.
  var photoItem: PhotosPickerItem? {
    didSet { choose(photoItem) }
  }

  /// Loads a photo picked in Photos or
  /// shared from another app (none: the
  /// picker was closed).
  func choose(
    _ source: (some PhotoSource)?
  ) {
    forget()
    guard let source else {
      return
    }
    stage = .opening
    let mine = request
    working = Task {
      await load(from: source, request: mine)
    }
  }

  /// Opens the photo `source` gives, unless
  /// something newer than `request` came.
  func load(
    from source: some PhotoSource,
    request mine: Int
  ) async {
    do {
      let picked = try await source.photo()
      await open(
        picked?.bytes,
        name: nil,
        request: mine,
        live: picked?.isLive == true
      )
    } catch {
      let problem = error as? Problem
      show(
        .problem(problem ?? .unreadable),
        request: mine
      )
    }
  }

  /// Drops work still running.
  private func forget() {
    working?.cancel()
    working = nil
    isCopying = false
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
    isCopying = false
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
  /// be read; `live`: a Live Photo's
  /// still), away from the main actor.
  func open(
    _ bytes: [UInt8]?,
    name: String?,
    request mine: Int,
    live: Bool = false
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
      bytes, name: name, checked, live: live
    )
    show(next, request: mine)
  }

  /// The stage for `bytes`, once checked.
  static func opened(
    _ bytes: [UInt8],
    name: String?,
    _ checked: Result<Checked, Problem>,
    live: Bool = false
  ) -> Stage {
    switch checked {
    case .success(let checked):
      .photo(Photo(
        bytes: bytes,
        name: name,
        inspection: checked.inspection,
        drawing: checked.drawing,
        isLive: live
      ))
    case .failure(let problem):
      .problem(problem)
    }
  }

  /// Makes a clean copy of the photo, saves
  /// it, reads the saved file back and
  /// compares it with the photo, away from
  /// the main actor.
  func clean() {
    guard case .photo(let photo) = stage,
      !isCopying
    else { return }
    forget()
    isCopying = true
    let mine = request
    working = Task {
      let made = await exporter.copy(
        of: photo.inspection,
        generation: mine
      )
      if let made {
        let next = Self.copied(photo, made)
        show(next, request: mine)
      }
    }
  }

  /// The stage for a copy of `photo`.
  static func copied(
    _ photo: Photo,
    _ made: Result<Copy, Problem>
  ) -> Stage {
    switch made {
    case .success(let copy):
      .copy(photo, copy)
    case .failure(let problem):
      .problem(problem)
    }
  }

  /// `bytes` checked (`Checked.of`), away
  /// from the main actor.
  @concurrent
  nonisolated static func check(
    _ bytes: [UInt8]
  ) async -> sending Checked.Outcome {
    Checked.of(bytes)
  }

  /// Back to the start; saved copies are
  /// deleted.
  func startOver() {
    // Clearing it drops work still
    // running (`choose`).
    photoItem = nil
    stage = .start
    let mine = request
    clearing = Task {
      await exporter.clear(generation: mine)
    }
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
