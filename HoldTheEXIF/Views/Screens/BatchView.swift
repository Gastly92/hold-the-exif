import SwiftUI

/// Several photos or videos cleaned, each
/// copy checked on its own: only those that
/// passed are offered to share.
struct BatchView: View {
  let results: [Cleaned]
  let session: Session

  init(
    results: [Cleaned],
    session: Session
  ) {
    self.results = results
    self.session = session
  }

  private var passed: [URL] {
    Cleaned.passed(results)
  }

  var body: some View {
    List {
      Section {
        verdict
      } footer: {
        if !passed.isEmpty {
          saved
        }
      }
      Section(heading) {
        ForEach(results, id: \.number) {
          row($0)
        }
      }
    }
    .navigationTitle("Clean Copies")
    .toolbar {
      StartOverButton(session: session)
    }
    .safeAreaInset(edge: .bottom) {
      if !passed.isEmpty {
        share
      }
    }
  }

  /// What the list holds.
  private var heading: LocalizedStringKey {
    results.contains(where: \.isVideo)
      ? "Photos and Videos"
      : "Photos"
  }

  @ViewBuilder
  private var verdict: some View {
    if passed.count == results.count {
      Label(
        """
        Checked: metadata removed
        """,
        systemImage: "checkmark.seal.fill"
      )
      .foregroundStyle(.green)
    } else {
      Label(
        """
        Some didn't pass the check. Only \
        the rest can be shared.
        """,
        systemImage: ProblemView.icon
      )
      .foregroundStyle(.orange)
    }
  }

  /// The main action, always in reach at
  /// the bottom of the screen.
  private var share: some View {
    ShareLink(items: passed) {
      Label(
        "Share or Save Copies",
        systemImage: "square.and.arrow.up"
      )
      .fullWidth()
    }
    .pinned()
  }

  /// What the copies are saved as, and
  /// what each check covers.
  @ViewBuilder
  private var saved: some View {
    if results.contains(where: \.isVideo) {
      Text("""
        Saved as Photo 1, Video 1 and so \
        on. Only hidden data is removed, not \
        what's seen or heard.
        """)
    } else {
      Text("""
        Saved as Photo 1, Photo 2 and so \
        on. Only hidden data is removed, not \
        what's visible.
        """)
    }
  }

  @ViewBuilder
  private func row(
    _ one: Cleaned
  ) -> some View {
    if let copy = one.copy {
      // Built now, shown on a tap: the
      // same screen as `copy` pictures.
      NavigationLink(
        destination: CopyView(
          copy: copy,
          live: one.isLive,
          video: one.isVideo,
          session: session
        )
      ) {
        BatchRow(cleaned: one)
      }
      .testID("batch.\(one.number)")
    } else {
      BatchRow(cleaned: one)
    }
  }
}
