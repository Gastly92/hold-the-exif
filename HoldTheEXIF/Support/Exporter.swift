import Foundation

/// Makes clean copies: saves each, reads
/// it back and checks it, one at a time
/// and away from the main actor.
actor Exporter {
  private let store: any CopyStore

  init(store: any CopyStore) {
    self.store = store
  }

  /// Deletes every copy saved.
  func clear() {
    store.clear()
  }

  /// A checked clean copy of `photo`, or
  /// why not.
  func copy(
    of photo: Inspection
  ) -> sending Result<Copy, Problem> {
    Self.copy(of: photo, in: store)
  }

  /// A clean copy of `photo` saved in
  /// `store`, replacing any other, read
  /// back and compared with `photo`.
  nonisolated static func copy(
    of photo: Inspection,
    in store: any CopyStore
  ) -> Result<Copy, Problem> {
    store.clear()
    let bytes = Cleaner.clean(photo.file)
      .bytes
    guard let url = try? store.save(bytes)
    else { return .failure(.notSaved) }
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
      bytes: saved,
      report: report,
      drawing: after.drawing
    ))
  }
}
