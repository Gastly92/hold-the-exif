import Foundation

/// Opening a video: inspected in parts
/// from its file, never read whole.
extension Session {
  /// Inspects the video kept at `url`, away
  /// from the main actor.
  func openVideo(
    _ url: URL,
    name: String?,
    request mine: Int
  ) async {
    let checked = await Self.inspect(
      video: url
    )
    // Came too late: another pick is
    // newer, so this copy isn't needed.
    guard mine == request else {
      Videos.drop(url)
      return
    }
    let next = Self.opened(
      video: checked, name: name
    )
    show(next, request: mine)
  }

  /// The video at `url` inspected, or why
  /// not.
  @concurrent
  nonisolated static func inspect(
    video url: URL
  ) async -> sending Result<
    Inspection, Problem
  > {
    guard let source = try? FileBytes(url)
    else { return .failure(.unreadable) }
    return Opening.video(source, at: url)
  }

  /// The stage for a video, once checked.
  static func opened(
    video checked: Result<
      Inspection, Problem
    >,
    name: String?
  ) -> Stage {
    switch checked {
    case .success(let found):
      .photo(Photo(
        size: found.video?.size ?? 0,
        name: name,
        inspection: found,
        drawing: nil
      ))
    case .failure(let problem):
      .problem(problem)
    }
  }
}

extension Stage {
  /// The kept video this stage shows, if
  /// any.
  var video: URL? {
    switch self {
    case .photo(let photo),
      .copy(let photo, _),
      .failed(let photo, _):
      guard case .video(_, let url) =
        photo.inspection.source
      else { return nil }
      return url
    default:
      return nil
    }
  }

  /// Whether it holds a clean copy that
  /// passed its check, which Start Over
  /// deletes: a copy that failed, or a
  /// batch with none, has nothing to lose.
  var holdsCopies: Bool {
    switch self {
    case .copy(_, let copy):
      copy.report.isClean
    case .batch(let results):
      results.contains(where: \.passed)
    default:
      false
    }
  }
}

extension Session {
  /// Start Over, tapped: goes back at once
  /// when nothing would be lost. Returns
  /// whether to ask first instead, as
  /// clean copies would be deleted.
  func leave() -> Bool {
    guard stage.holdsCopies else {
      startOver()
      return false
    }
    return true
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
}
