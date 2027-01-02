import Foundation

/// Makes clean copies: saves each, reads
/// it back and checks it, one at a time
/// and away from the main actor.
actor Exporter {
  private let store: any CopyStore
  /// The newest work done (each comes
  /// with a number that grows: the
  /// session's request).
  private var newest = 0

  init(store: any CopyStore) {
    self.store = store
  }

  /// Deletes every copy saved, unless
  /// newer work came.
  func clear(generation: Int) {
    guard take(generation) else {
      return
    }
    store.clear()
  }

  /// A checked clean copy of `photo`, or
  /// why not (with a `number`, kept with
  /// the others of a batch); nil, touching
  /// no file, if newer work came or it was
  /// cancelled.
  func copy(
    of photo: Inspection,
    generation: Int,
    number: Int? = nil,
    checking: (@Sendable () -> Void)? = nil
  ) -> sending Result<Copy, Problem>? {
    guard take(generation) else {
      return nil
    }
    return Self.copy(
      of: photo,
      in: store,
      number: number,
      checking: checking
    )
  }

  /// Whether work numbered `generation`
  /// may run (it isn't cancelled and no
  /// newer work ran); if so, it's newest.
  /// Nothing awaits while work runs, so
  /// it runs whole.
  private func take(
    _ generation: Int
  ) -> Bool {
    guard generation >= newest,
      !Task.isCancelled
    else { return false }
    newest = generation
    return true
  }

  /// A clean copy of `photo` saved in
  /// `store`, read back and compared with
  /// `photo`. It replaces any other, or
  /// with a `number` joins a batch's.
  nonisolated static func copy(
    of photo: Inspection,
    in store: any CopyStore,
    number: Int? = nil,
    checking: (@Sendable () -> Void)? = nil
  ) -> Result<Copy, Problem> {
    if number == nil {
      store.clear()
    }
    if case let .video(file, url) =
      photo.source {
      return video(
        photo,
        source: (file, url),
        in: store,
        number: number,
        checking: checking
      )
    }
    let bytes = Cleaner.bytes(of: photo)
    let url: URL
    do {
      url = try store.save(
        bytes, number: number
      )
    } catch {
      return .failure(unsaved(error))
    }
    checking?()
    let back = try? Data(contentsOf: url)
    let saved = back.map { [UInt8]($0) }
      ?? []
    guard case .success(let after) =
      Checked.of(saved)
    else { return .failure(.unchecked) }
    let report = Report(
      before: photo,
      after: after.inspection
    )
    return .success(Copy(
      url: url,
      report: report,
      drawing: after.drawing
    ))
  }

  /// Why a copy wasn't saved, from what
  /// the store threw: its own reason (no
  /// storage left), or simply not saved.
  nonisolated private static func unsaved(
    _ error: any Error
  ) -> Problem {
    error as? Problem ?? .notSaved
  }

  /// A clean copy of the video `photo`
  /// (read as `file`, saved at `url`, as
  /// a batch's `number`): copied whole,
  /// changed in place (`VideoCleaner`),
  /// read back and compared with `photo`.
  nonisolated private static func video(
    _ photo: Inspection,
    source: (VideoFile, URL),
    in store: any CopyStore,
    number: Int?,
    checking: (@Sendable () -> Void)?
  ) -> Result<Copy, Problem> {
    let (file, url) = source
    let saved: URL
    do {
      saved = try store.copy(
        url,
        named: Exports.videoName(
          file, number: number
        )
      )
    } catch {
      return .failure(unsaved(error))
    }
    guard !Task.isCancelled,
      let patches = try? VideoCleaner
        .patches(file),
      (try? Videos.apply(patches, to: saved))
        != nil, !Task.isCancelled
    else { return .failure(.notSaved) }
    checking?()
    let back = (try? FileBytes(saved)).map {
      Opening.video($0, at: saved)
    }
    guard case .success(let after) = back
    else { return .failure(.unchecked) }
    return .success(Copy(
      url: saved,
      report: Report(
        before: photo, after: after
      ),
      drawing: nil
    ))
  }
}
