import SwiftUI

/// A clean copy, reopened and checked:
/// what was removed and kept, and whether
/// the picture is unchanged. Only a copy
/// that passes is offered to share.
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
          saved
        }
      }
      kept
      rows(
        "Removed",
        kinds: report.kinds(.removed)
      )
      wrong
      media
      absent
    }
    .navigationTitle("Clean Copy")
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
        "Checked: metadata removed",
        systemImage: "checkmark.seal.fill"
      )
      .foregroundStyle(.green)
    } else {
      Label(
        """
        This copy didn't pass the check, so \
        it isn't offered.
        """,
        systemImage: ProblemView.icon
      )
      .foregroundStyle(.orange)
    }
  }

  private var still: some View {
    Label(
      """
      A still photo: the Live Photo's \
      motion isn't included.
      """,
      systemImage: "livephoto"
    )
  }

  /// The main action, always in reach at
  /// the bottom of the screen.
  private var share: some View {
    ShareLink(item: copy.url) {
      Label(
        "Share or Save Copy",
        systemImage: "square.and.arrow.up"
      )
      .fullWidth()
    }
    .pinned()
  }

  /// What the copy is saved as, and what
  /// the check covers.
  @ViewBuilder
  private var saved: some View {
    if video {
      Text("""
        Saved as \(name), without the \
        video's file name. The check \
        covers the data listed here, not \
        what can be seen or heard in it. \
        Your original stays as it was.
        """)
    } else {
      Text("""
        Saved as \(name), without the \
        photo's file name. The check \
        covers the data listed here, not \
        what's visible in the picture. \
        Your original stays as it was.
        """)
    }
  }

  /// Whether the picture (and a video's
  /// sound) is unchanged.
  @ViewBuilder
  private var media: some View {
    if video {
      Section {
        LabeledContent("Video and sound") {
          picture
        }
      } footer: {
        Text("""
          The video's picture and sound \
          data are compared byte for byte \
          with the original's.
          """)
      }
    } else {
      Section {
        LabeledContent("Picture") { picture }
      } footer: {
        Text("""
          The picture's compressed data is \
          compared byte for byte with the \
          photo's.
          """)
      }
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
    if !left.isEmpty || !lost.isEmpty {
      Section("Not as Expected") {
        rows(left, .remaining)
        rows(lost, .lost)
      }
    }
  }

  @ViewBuilder
  private var picture: some View {
    if report.sameImage {
      Text("Unchanged, not re-encoded")
    } else {
      Text("Changed")
    }
  }

  @ViewBuilder
  private var absent: some View {
    let kinds = report.kinds(.absent)
    if !kinds.isEmpty {
      Section("Not in the Photo") {
        Text(
          kinds.map(\.title)
            .formatted(.list(type: .and))
        )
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
