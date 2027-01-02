import Foundation
import Observation
import PhotosUI
import SwiftUI

/// A photo or video the user picked, as
/// supplied.
struct Photo {
  /// Its size in bytes.
  let size: Int
  /// Its file name, when picked in Files.
  let name: String?
  let inspection: Inspection
  /// Its picture, drawn small (none for a
  /// video, read but never drawn).
  let drawing: Drawing?
  /// Whether it's a Live Photo's still: a
  /// copy leaves the motion out.
  var isLive = false
}

/// A clean copy, saved and reopened.
struct Copy {
  /// Where it's saved, to share.
  let url: URL
  /// How it compares with the photo.
  let report: Report
  /// Its picture, drawn small (none for a
  /// video, or for one of several).
  let drawing: Drawing?
  /// Whether its picture is drawn from its
  /// file when shown (`preview`): a photo
  /// of several, kept without a drawing so
  /// any number fit in memory.
  var redraws = false
}

/// Where the app is.
enum Stage {
  /// No photo yet.
  case start
  /// A photo, or a video, being opened.
  case opening(video: Bool)
  /// A photo inspected.
  case photo(Photo)
  /// A copy made and checked.
  case copy(Photo, Copy)
  /// A batch counts completed items.
  /// One item counts completed steps
  /// (writing, then verification).
  case cleaning(done: Int, count: Int)
  /// Several photos cleaned.
  case batch([Cleaned])
  /// Something went wrong.
  case problem(Problem)
  /// A copy of the photo couldn't be made
  /// or checked: it's kept to try again.
  case failed(Photo, Problem)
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
  let exporter: Exporter

  init(
    stage: Stage = .start,
    store: any CopyStore = Exports()
  ) {
    self.stage = stage
    exporter = Exporter(store: store)
  }

  /// The Photos picker's selection:
  /// picking a photo loads it.
  var photoItems: [PhotosPickerItem] = [] {
    didSet { pick(photoItems) }
  }

  /// Opens one photo picked in Photos, or
  /// cleans several (none: the picker was
  /// closed).
  func pick(_ items: [PhotosPickerItem]) {
    if items.count > 1 {
      clean(items)
    } else {
      choose(
        items.first,
        video: items.first?.isMovie == true
      )
    }
  }

  /// Loads a photo picked in Photos or
  /// shared from another app (none: the
  /// picker was closed); `video` says
  /// what's opening.
  func choose(
    _ source: (some PhotoSource)?,
    video: Bool = false
  ) {
    forget()
    guard let source else {
      return
    }
    stage = .opening(video: video)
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
      switch try await source.pick() {
      case .video(let url):
        await openVideo(
          url, name: nil, request: mine
        )
      case .photo(let picked):
        await open(
          picked.bytes,
          name: nil,
          request: mine,
          live: picked.isLive
        )
      case .none:
        await open(
          nil, name: nil, request: mine
        )
      }
    } catch {
      let problem = error as? Problem
      show(
        .problem(problem ?? .unreadable),
        request: mine
      )
    }
  }

  /// Drops work still running.
  func forget() {
    working?.cancel()
    working = nil
    isCopying = false
    request += 1
  }

  /// Shows `next`, unless something newer
  /// than `mine` came.
  func show(
    _ next: Stage,
    request mine: Int
  ) {
    guard mine == request else {
      return
    }
    isCopying = false
    stage = next
    Videos.clear(keeping: next.video)
  }

  /// The Files picker's result.
  nonisolated func importFile(
    _ result: Result<[URL], any Error>
  ) {
    let pick = FilePick(result)
    Task { @MainActor in
      self.receive(pick)
    }
  }

  /// Opens a file picked in Files, or
  /// cleans several.
  func receive(_ pick: FilePick) {
    switch pick {
    case .cancelled:
      return
    case .failed:
      refuse(.unreadable)
    case .files(let urls):
      if urls.count > 1 {
        clean(urls.map(PickedFile.init))
      } else {
        let url = urls[0]
        run { mine in
          await self.open(
            url, request: mine
          )
        }
        stage = .opening(
          video: Self.isVideo(url)
        )
      }
    }
  }

  /// Shows `problem`, dropping work still
  /// running.
  func refuse(_ problem: Problem) {
    forget()
    stage = .problem(problem)
  }

  /// Runs `job` as the newest work, with
  /// its request number.
  func run(
    _ job: @escaping @MainActor (Int) async
      -> Void
  ) {
    forget()
    let mine = request
    working = Task { await job(mine) }
  }

  /// Reads and opens the file at `url`.
  private func open(
    _ url: URL,
    request mine: Int
  ) async {
    let name = url.lastPathComponent
    switch await Self.fetch(url) {
    case .success(.video(let kept)):
      await openVideo(
        kept, name: name, request: mine
      )
    case .success(.photo(let picked)):
      await open(
        picked.bytes,
        name: name,
        request: mine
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
        size: bytes.count,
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
    stage = .cleaning(done: 0, count: 1)
    let mine = request
    working = Task {
      let made = await exporter.copy(
        of: photo.inspection,
        generation: mine
      ) {
        Task { @MainActor in
          self.checking(request: mine)
        }
      }
      if let made {
        let next = Self.copied(photo, made)
        show(next, request: mine)
      }
    }
  }

  /// Try Again, tapped: makes the copy
  /// that failed once more, from the photo
  /// kept.
  func retry() {
    guard case .failed(let photo, _) = stage
    else { return }
    stage = .photo(photo)
    clean()
  }

  /// Ignore a delayed update after
  /// cancellation or completion.
  func checking(request mine: Int) {
    if mine == request, isCopying {
      stage = .cleaning(done: 1, count: 1)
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
      .failed(photo, problem)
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
    photoItems = []
    stage = .start
    Videos.clear()
    let mine = request
    clearing = Task {
      await exporter.clear(generation: mine)
    }
  }
}
