import Foundation

/// What each screen state shows, for UI and
/// snapshot tests: made-up photos
/// (`SamplePhoto`), never real ones.
extension ScreenID {
  /// The sample's file name, as if picked
  /// in Files.
  static let sampleName = "IMG_0042.jpg"
  /// The HEIC sample's file name.
  static let heicName = "IMG_0043.heic"

  /// Screens showing a Live Photo's still.
  private static let live: Set<Self> = [
    .livePhoto, .liveCopy,
  ]
  /// Screens showing the HEIC sample.
  private static let heic = live.union([
    .heicPhoto, .heicCopy, .heicDetails,
  ])
  /// Screens showing a clean copy.
  private static let copies: Set<Self> = [
    .copy, .heicCopy, .liveCopy,
  ]

  /// A session at this screen's state.
  @MainActor
  func session(
    store: any CopyStore = Exports()
  ) -> Session {
    if let fixed {
      return Session(
        stage: fixed, store: store
      )
    }
    if let batch = batch(store: store) {
      return Session(
        stage: .batch(batch), store: store
      )
    }
    let bytes: [UInt8]? = switch self {
    case .photo, .copy, .shared:
      SamplePhoto.tagged
    case .turned, .details:
      SamplePhoto.turned
    case .plainPhoto:
      SamplePhoto.plain
    case .heicPhoto, .heicCopy, .livePhoto,
      .liveCopy:
      SamplePhoto.taggedHEIC
    case .heicDetails:
      SamplePhoto.turnedHEIC
    case .unsupported:
      SamplePhoto.png
    case .damaged:
      SamplePhoto.damaged
    default:
      nil
    }
    // As the session would show them, made
    // here and now (the samples are small).
    let name = Self.heic.contains(self)
      ? Self.heicName : Self.sampleName
    var stage = bytes.map {
      Session.opened(
        $0,
        name: name,
        Checked.of($0),
        live: Self.live.contains(self)
      )
    } ?? .start
    if Self.copies.contains(self),
      case .photo(let photo) = stage {
      let made = Exporter.copy(
        of: photo.inspection, in: store
      )
      stage = Session.copied(photo, made)
    }
    return Session(
      stage: stage,
      store: store
    )
  }

  /// This screen's stage, if it isn't a
  /// sample photo's.
  private var fixed: Stage? {
    switch self {
    case .unchecked:
      Self.failedCopy
    case .opening:
      .opening
    case .cleaning:
      .cleaning(done: 2, count: 5)
    default:
      nil
    }
  }

  /// What Done does: in the Share
  /// extension it closes the sheet; on the
  /// `shared` screen it goes back to the
  /// start, so a UI test can see the tap.
  @MainActor
  var done: ScreenHost.Done? {
    guard self == .shared else {
      return nil
    }
    return { @MainActor session in
      session.startOver()
    }
  }

  /// Several photos cleaned: a JPEG and a
  /// Live Photo's still, and on
  /// `batchMixed` also a damaged photo
  /// and a copy that failed its check.
  private func batch(
    store: any CopyStore
  ) -> [Cleaned]? {
    let mixed = self == .batchMixed
    guard self == .batch || mixed else {
      return nil
    }
    var all = [
      Self.cleaned(
        SamplePhoto.tagged,
        number: 1,
        in: store
      ),
      Self.cleaned(
        SamplePhoto.taggedHEIC,
        number: 2,
        in: store,
        live: true
      ),
    ]
    guard mixed else {
      return all
    }
    all.append(Self.cleaned(
      SamplePhoto.damaged,
      number: 3,
      in: store
    ))
    if case let .copy(_, bad) =
      Self.failedCopy {
      all.append(Cleaned(
        number: 4, outcome: .success(bad)
      ))
    }
    return all
  }

  /// `bytes` checked and copied as a
  /// batch's number `number`.
  private static func cleaned(
    _ bytes: [UInt8],
    number: Int,
    in store: any CopyStore,
    live: Bool = false
  ) -> Cleaned {
    let made = Checked.of(bytes).flatMap {
      Exporter.copy(
        of: $0.inspection,
        in: store,
        number: number
      )
    }
    return Cleaned(
      number: number,
      outcome: made,
      isLive: live
    )
  }

  /// A copy that failed its check: data
  /// left in, the orientation lost and the
  /// picture changed, as a bad export would.
  private static var failedCopy: Stage {
    let bytes = SamplePhoto.tagged
    let checked = try? Checked.of(bytes)
      .get()
    let file = try? JPEGFile(bytes: bytes)
    let parts = file?.segments ?? []
    return checked.map { found in
      let photo = found.inspection
      let kept = parts.filter {
        Role($0) != .exif
      }
      let bad = JPEGFile(
        segments: Array(kept.dropLast())
      )
      let report = Report(
        before: photo,
        after: Inspection(file: bad)
      )
      let copy = Copy(
        url: URL(filePath: "/dev/null"),
        report: report,
        drawing: found.drawing
      )
      let shown = Photo(
        bytes: bytes,
        name: sampleName,
        inspection: photo,
        drawing: found.drawing
      )
      return Stage.copy(shown, copy)
    } ?? .start
  }
}
