import Foundation

/// What each screen state shows, for UI and
/// snapshot tests: made-up photos
/// (`SamplePhoto`), never real ones.
extension ScreenID {
  /// The sample's file name, as if picked
  /// in Files.
  static let sampleName = "IMG_0042.jpg"

  /// A session at this screen's state.
  @MainActor
  func session(
    store: any CopyStore = Exports()
  ) -> Session {
    if self == .unchecked {
      return Session(
        stage: Self.failedCopy,
        store: store
      )
    }
    let bytes: [UInt8]? = switch self {
    case .photo, .copy:
      SamplePhoto.tagged
    case .turned, .details:
      SamplePhoto.turned
    case .plainPhoto:
      SamplePhoto.plain
    case .notJPEG:
      SamplePhoto.heic
    case .damaged:
      SamplePhoto.damaged
    default:
      nil
    }
    // As the session would show them, made
    // here and now (the samples are small).
    var stage = bytes.map {
      Session.opened(
        $0,
        name: Self.sampleName,
        Checked.of($0)
      )
    } ?? .start
    if self == .copy,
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

  /// A copy that failed its check: data
  /// left in, the orientation lost and the
  /// picture changed, as a bad export would.
  private static var failedCopy: Stage {
    let bytes = SamplePhoto.tagged
    let checked = try? Checked.of(bytes)
      .get()
    return checked.map { found in
      let photo = found.inspection
      let kept = photo.file.segments.filter {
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
        bytes: bad.bytes,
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
