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
    if passed.isEmpty {
      Label(
        "No copies passed verification",
        systemImage: ProblemView.icon
      )
      .font(.headline)
      .listRowBackground(
        Color.orange.opacity(0.12)
      )
    } else {
      let total = results.count
      let ready = passed.count
      let all = ready == total
      Label(
        "\(ready) of \(total) copies ready",
        systemImage: all
          ? "checkmark.seal.fill"
          : ProblemView.icon
      )
      .font(.headline)
      .listRowBackground(
        (all ? Color.green : Color.orange)
          .opacity(0.12)
      )
    }
  }

  /// The main action, always in reach at
  /// the bottom of the screen.
  private var share: some View {
    ShareLink(items: passed) {
      Label(
        "Share \(passed.count) Copies",
        systemImage: "square.and.arrow.up"
      )
      .fullWidth()
    }
    .accessibilityHint(
      "Save or send the verified copies."
    )
    .pinned()
  }

  /// What the copies that passed are saved
  /// as, and what each check covers.
  @ViewBuilder
  private var saved: some View {
    if Cleaned.passedVideo(results) {
      Text("""
        Copies that passed use names like \
        Photo 1 and Video 1. Their picture \
        and sound are identical to the \
        originals.
        """)
    } else {
      Text("""
        Copies that passed use names like \
        Photo 1 and Photo 2. Their pictures \
        are identical to the originals.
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
