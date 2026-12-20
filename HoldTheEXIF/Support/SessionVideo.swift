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
