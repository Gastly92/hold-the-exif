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
  /// The video sample's file name.
  static let videoName = "IMG_0044.MOV"
  /// The PNG sample's file name.
  static let pngName = "IMG_0045.PNG"

  /// Screens showing a Live Photo's still.
  private static let live: Set<Self> = [
    .livePhoto, .liveCopy,
  ]
  /// Screens showing the HEIC sample.
  private static let heic = live.union([
    .heicPhoto, .heicCopy, .heicDetails,
  ])
  /// Screens showing a PNG sample.
  private static let pngs: Set<Self> = [
    .pngPhoto, .pngDetails,
  ]
  /// Screens showing the video sample.
  private static let videos: Set<Self> = [
    .video, .videoCopy, .videoDetails,
  ]
  /// Screens showing a clean copy, or
  /// that one couldn't be saved.
  private static let copies: Set<Self> = [
    .copy, .heicCopy, .liveCopy, .plainCopy,
    .notSaved,
  ]

  /// The sample photo this screen opens,
  /// if any.
  private var sample: [UInt8]? {
    switch self {
    case .photo, .copy, .shared:
      SamplePhoto.tagged
    case .turned, .details:
      SamplePhoto.turned
    case .plainPhoto, .plainCopy, .notSaved:
      SamplePhoto.plain
    case .heicPhoto, .heicCopy, .livePhoto,
      .liveCopy:
      SamplePhoto.taggedHEIC
    case .heicDetails:
      SamplePhoto.turnedHEIC
    case .pngPhoto:
      SamplePhoto.taggedPNG
    case .pngDetails:
      SamplePhoto.turnedPNG
    case .unsupported:
      SamplePhoto.gif
    case .damaged:
      SamplePhoto.damaged
    default:
      nil
    }
  }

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
    if Self.videos.contains(self) {
      return Session(
        stage: video(store: store),
        store: store
      )
    }
    let bytes = sample
    // As the session would show them, made
    // here and now (the samples are small).
    let name = Self.heic.contains(self)
      ? Self.heicName : Self.sampleName
    let shown = Self.pngs.contains(self)
      ? Self.pngName : name
    var stage = bytes.map {
      Session.opened(
        $0,
        name: shown,
        Checked.of($0),
        live: Self.live.contains(self)
      )
    } ?? .start
    if Self.copies.contains(self),
      case .photo(let photo) = stage {
      let made: Result<Copy, Problem> =
        self == .notSaved
        ? .failure(.notSaved)
        : Exporter.copy(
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
      .opening(video: false)
    case .openingVideo:
      .opening(video: true)
    case .making:
      .cleaning(done: 0, count: 1)
    case .checking:
      .cleaning(done: 1, count: 1)
    case .batchFailed:
      .batch([1, 2].map { number in
        Cleaned(
          number: number,
          named: number,
          outcome: .failure(.unreadable)
        )
      })
    case .cleaning:
      .cleaning(done: 2, count: 5)
    default:
      nil
    }
  }

  /// What Done does: in the Share
  /// extension it closes the sheet; on the
  /// `shared` screens it goes back to the
  /// start, so a UI test can see the tap.
  @MainActor
  var done: ScreenHost.Done? {
    let shared: [Self] = [
      .shared, .sharedFormats,
    ]
    guard shared.contains(self) else {
      return nil
    }
    return { @MainActor session in
      session.startOver()
    }
  }

  /// Several photos cleaned: a JPEG and a
  /// Live Photo's still, and on
  /// `batchMixed` also a damaged photo
  /// and a copy that failed its check; on
  /// `batchVideo`, a JPEG and a video.
  private func batch(
    store: any CopyStore
  ) -> [Cleaned]? {
    if self == .batchVideo {
      return Self.withVideo(store: store)
    }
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
        number: 4,
        named: 4,
        outcome: .success(bad)
      ))
    }
    return all
  }

  /// `bytes` checked and copied as a
  /// batch's photo number `number`.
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
      named: number,
      outcome: made,
      isLive: live
    )
  }

  /// A JPEG and the video sample, cleaned
  /// together: Photo 1 and Video 1.
  private static func withVideo(
    store: any CopyStore
  ) -> [Cleaned] {
    let made = sampleVideo?.flatMap {
      Exporter.copy(
        of: $0, in: store, number: 1
      )
    }
    let video = Cleaned(
      number: 2,
      named: 1,
      outcome: made ?? .failure(.unreadable),
      isVideo: true
    )
    return [
      cleaned(
        SamplePhoto.tagged,
        number: 1,
        in: store
      ),
      video,
    ]
  }

  /// The video sample, saved as a file and
  /// opened.
  private static var sampleVideo: Result<
    Inspection, Problem
  >? {
    let url = FileManager.default
      .temporaryDirectory
      .appending(path: videoName)
    try? Data(SamplePhoto.taggedVideo)
      .write(to: url)
    let source = try? FileBytes(url)
    return source.map {
      Opening.video($0, at: url)
    }
  }

  /// The video sample opened (and on
  /// `videoCopy`, copied), as the session
  /// would show it.
  @MainActor
  private func video(
    store: any CopyStore
  ) -> Stage {
    let checked = Self.sampleVideo
    let stage = checked.map {
      Session.opened(
        video: $0, name: Self.videoName
      )
    } ?? .start
    guard self == .videoCopy,
      case .photo(let photo) = stage
    else { return stage }
    let made = Exporter.copy(
      of: photo.inspection, in: store
    )
    return Session.copied(photo, made)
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
        size: bytes.count,
        name: sampleName,
        inspection: photo,
        drawing: found.drawing
      )
      return Stage.copy(shown, copy)
    } ?? .start
  }
}
