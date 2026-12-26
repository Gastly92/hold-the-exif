import SwiftUI

/// A clean copy, reopened and checked:
/// what was removed and kept, and whether
/// the picture is still the original's.
/// Only a copy that passes is offered to
/// share.
struct CopyView: View {
  let copy: Copy
  /// Whether it's a Live Photo's still.
  let live: Bool
  /// Whether it's a video's copy.
  let video: Bool
  let session: Session

  init(
    copy: Copy,
    live: Bool,
    video: Bool,
    session: Session
  ) {
    self.copy = copy
    self.live = live
    self.video = video
    self.session = session
  }

  private var report: Report { copy.report }
  private var name: String {
    copy.url.lastPathComponent
  }

  var body: some View {
    List {
      Section {
        verdict
        if live {
          still
        }
        if let drawing = copy.drawing {
          Preview(drawing)
        }
      } footer: {
        if report.isClean {
          VStack(
            alignment: .leading,
            spacing: 4
          ) {
            Text(
              verbatim: report.removalSummary
            )
            saved
          }
        }
      }
      wrong
      rows(
        "Removed",
        kinds: report.kinds(.removed)
      )
      kept
    }
    .navigationTitle("Clean Copy")
    .navigationBarTitleDisplayMode(.inline)
    .toolbar {
      StartOverButton(session: session)
    }
    .safeAreaInset(edge: .bottom) {
      if report.isClean {
        share
      }
    }
  }

  @ViewBuilder
  private var verdict: some View {
    if report.isClean {
      Label(
        "Clean copy verified",
        systemImage: "checkmark.seal.fill"
      )
      .font(.headline)
      .listRowBackground(
        Color.green.opacity(0.12)
      )
    } else {
      Label(
        """
        This copy didn't pass the check, so \
        it can't be shared.
        """,
        systemImage: ProblemView.icon
      )
      .font(.headline)
      .listRowBackground(
        Color.orange.opacity(0.12)
      )
    }
  }

  private var still: some View {
    Label(
      "A still photo, without the motion.",
      systemImage: "livephoto"
    )
  }

  /// The main action, always in reach at
  /// the bottom of the screen.
  private var share: some View {
    ShareLink(item: copy.url) {
      Label(
        "Share or Save",
        systemImage: "square.and.arrow.up"
      )
      .fullWidth()
    }
    .accessibilityHint(
      "Save or send the clean copy."
    )
    .pinned()
  }

  /// What the copy is saved as, and what
  /// the check covers.
  @ViewBuilder
  private var saved: some View {
    if video {
      Text("""
        Temporary copy: \(name). Picture \
        and sound unchanged, not \
        re-encoded.
        """)
    } else {
      Text("""
        Temporary copy: \(name). Picture \
        unchanged, not recompressed.
        """)
    }
  }

  @ViewBuilder
  private func rows(
    _ title: LocalizedStringKey,
    kinds: [Kind]
  ) -> some View {
    if !kinds.isEmpty {
      Section(title) {
        ForEach(kinds, id: \.self) {
          KindRow(kind: $0)
        }
      }
    }
  }

  @ViewBuilder
  private var kept: some View {
    let kinds = report.kinds(.kept)
    if !kinds.isEmpty {
      Section("Kept") {
        ForEach(kinds, id: \.self) {
          KindRow(kind: $0, note: $0.reason)
        }
      }
    }
  }

  @ViewBuilder
  private var wrong: some View {
    let left = report.kinds(.remaining)
    let lost = report.kinds(.lost)
    let same = report.sameImage
    if !left.isEmpty || !lost.isEmpty
      || !same {
      Section("Not as Expected") {
        rows(left, .remaining)
        rows(lost, .lost)
        if !same {
          Label(
            """
            Picture or sound not identical \
            to the original
            """,
            systemImage: "photo"
          )
        }
      }
    }
  }

  private func rows(
    _ kinds: [Kind],
    _ outcome: Report.Outcome
  ) -> some View {
    ForEach(kinds, id: \.self) {
      KindRow(kind: $0, note: outcome.note)
    }
  }
}
