import SwiftUI

/// Shows one screen (`ScreenID`): where the
/// app starts, and each screen state UI and
/// snapshot tests open directly, and the
/// Share extension's flow. After that the
/// session's stage picks the screen.
struct ScreenHost: View {
  /// Closes the Share extension's sheet.
  typealias Done =
    @MainActor (Session) -> Void

  private let screen: ScreenID
  private let done: Done?
  @State private var session: Session

  init(
    screen: ScreenID,
    store: any CopyStore = Exports()
  ) {
    self.init(
      session: screen.session(store: store),
      done: screen.done,
      screen: screen
    )
  }

  /// `session`'s screens, with Done calling
  /// `done` if given: the Share extension
  /// opens the photo shared this way.
  init(
    session: Session,
    done: Done?,
    screen: ScreenID = .start
  ) {
    self.screen = screen
    self.done = done
    _session = State(initialValue: session)
  }

  var body: some View {
    NavigationStack {
      page.toolbar {
        if let done {
          ToolbarItem(
            placement: .cancellationAction
          ) {
            Button("Done") {
              done(session)
            }
          }
        }
      }
    }
    // The app's color, for links, icons
    // and bar buttons too.
    .tint(.indigo)
  }

  @ViewBuilder
  private var page: some View {
    switch (screen, session.stage) {
    case (.details, .photo(let photo)),
      (.heicDetails, .photo(let photo)),
      (.pngDetails, .photo(let photo)),
      (.videoDetails, .photo(let photo)):
      DetailsView(photo: photo)
    case (.formats, _),
      (.sharedFormats, _):
      FormatsView(links: done == nil)
    default:
      stage
    }
  }

  @ViewBuilder
  private var stage: some View {
    switch session.stage {
    case .start:
      StartView(
        session: session,
        links: done == nil
      )
    case .opening(let video):
      OpeningView(video: video)
    case .photo(let photo):
      PhotoView(
        photo: photo,
        session: session
      )
    case let .copy(photo, copy):
      CopyView(
        copy: copy,
        live: photo.isLive,
        video: photo.inspection.video != nil,
        session: session
      )
    case let .cleaning(done, count):
      CleaningView(
        done: done,
        of: count,
        session: session
      )
    case .batch(let results):
      BatchView(
        results: results,
        session: session
      )
    case .problem(let problem):
      ProblemView(
        problem: problem,
        session: session,
        retry: false
      )
    case .failed(_, let problem):
      ProblemView(
        problem: problem,
        session: session,
        retry: true
      )
    }
  }
}
