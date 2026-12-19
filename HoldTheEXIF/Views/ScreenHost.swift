import SwiftUI

/// Shows one screen (`ScreenID`): where the
/// app starts, and each screen state UI and
/// snapshot tests open directly. After that
/// the session's stage picks the screen.
struct ScreenHost: View {
  private let screen: ScreenID
  @State private var session: Session

  init(
    screen: ScreenID,
    store: any CopyStore = Exports()
  ) {
    self.screen = screen
    _session = State(
      initialValue: screen.session(
        store: store
      )
    )
  }

  var body: some View {
    NavigationStack {
      switch (screen, session.stage) {
      case (.details, .photo(let photo)),
        (.heicDetails, .photo(let photo)):
        DetailsView(photo: photo)
      default:
        stage
      }
    }
  }

  @ViewBuilder
  private var stage: some View {
    switch session.stage {
    case .start:
      StartView(session: session)
    case .photo(let photo):
      PhotoView(
        photo: photo,
        session: session
      )
    case .copy(_, let copy):
      CopyView(copy: copy, session: session)
    case .problem(let problem):
      ProblemView(
        problem: problem,
        session: session
      )
    }
  }
}
