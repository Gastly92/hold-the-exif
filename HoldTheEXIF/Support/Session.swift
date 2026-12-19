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
  /// The photo loading from Photos, if any.
  private(set) var loading:
    Task<Void, Never>?
  /// Counts picks: a Photos load opens its
  /// photo only if nothing was picked, and
  /// Choose Another wasn't tapped, since.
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
    loading = Task {
      await load(from: item, request: mine)
    }
  }

  /// Opens the photo `source` gives, unless
  /// a newer pick (`request`) replaced it.
  func load(
    from source: some PhotoSource,
    request mine: Int
  ) async {
    let data = try? await source.photoData()
    guard mine == request else {
      return
    }
    open(data.map { [UInt8]($0) }, name: nil)
  }

  /// Drops a Photos load still running.
  private func forget() {
    loading?.cancel()
    loading = nil
    request += 1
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
      switch Self.read(url) {
      case .success(let bytes):
        let name = url.lastPathComponent
        open(bytes, name: name)
      case .failure(let problem):
        stage = .problem(problem)
      }
    }
  }

  /// Inspects `bytes` (none: they couldn't
  /// be read).
  func open(
    _ bytes: [UInt8]?,
    name: String?
  ) {
    guard let bytes else {
      stage = .problem(.unreadable)
      return
    }
    switch Self.check(bytes) {
    case .success(let inspection):
      stage = .photo(Photo(
        bytes: bytes,
        name: name,
        inspection: inspection
      ))
    case .failure(let problem):
      stage = .problem(problem)
    }
  }

  /// Makes a clean copy of the photo, saves
  /// it, reads the saved file back and
  /// compares it with the photo.
  func clean() {
    guard case .photo(let photo) = stage
    else { return }
    store.clear()
    let bytes = Cleaner.clean(
      photo.inspection.file
    )
    .bytes
    guard let url = try? store.save(bytes)
    else {
      stage = .problem(.notSaved)
      return
    }
    let back = try? Data(contentsOf: url)
    let saved = back.map { [UInt8]($0) }
      ?? []
    guard case .success(let after) =
      Self.check(saved)
    else {
      stage = .problem(.unchecked)
      return
    }
    let report = Report(
      before: photo.inspection,
      after: after
    )
    stage = .copy(photo, Copy(
      url: url,
      bytes: saved,
      report: report
    ))
  }

  /// `bytes` inspected, if they're a JPEG
  /// with a picture ImageIO can draw.
  static func check(
    _ bytes: [UInt8]
  ) -> Result<Inspection, Problem> {
    Opening.inspect(bytes).flatMap {
      Picture.decodes(bytes)
        ? .success($0) : .failure(.damaged)
    }
  }

  /// Back to the start; saved copies are
  /// deleted.
  func startOver() {
    store.clear()
    // Clearing it drops a load still
    // running (`choose`).
    photoItem = nil
    stage = .start
  }

  /// The file at `url` (picked in Files),
  /// if it's small enough to open.
  static func read(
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
  static func release(
    _ url: URL,
    scoped: Bool
  ) {
    guard scoped else {
      return
    }
    url.stopAccessingSecurityScopedResource()
  }
}
