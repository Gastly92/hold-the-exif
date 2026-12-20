import SwiftUI

/// A clean copy, reopened and checked:
/// what was removed and kept, and whether
/// the picture is unchanged. Only a copy
/// that passes is offered to share.
struct CopyView: View {
  let copy: Copy
  /// Whether it's a Live Photo's still.
  let live: Bool
  let session: Session

  init(
    copy: Copy,
    live: Bool,
    session: Session
  ) {
    self.copy = copy
    self.live = live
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
        Preview(copy.drawing)
      }
      if report.isClean {
        share
      }
      kept
      rows(
        "Removed",
        kinds: report.kinds(.removed)
      )
      wrong
      Section {
        LabeledContent("Picture") { picture }
      } footer: {
        Text("""
          The picture's compressed data is \
          compared byte for byte with the \
          photo's.
          """)
      }
      absent
    }
    .navigationTitle("Clean Copy")
    .toolbar {
      StartOverButton(session: session)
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

  private var share: some View {
    Section {
      ShareLink(item: copy.url) {
        Label(
          "Share or Save Copy",
          systemImage: "square.and.arrow.up"
        )
      }
    } footer: {
      Text("""
        Saved as \(name), without the \
        photo's file name. The check \
        covers the data listed here, not \
        what's visible in the picture. \
        Your original stays as it was.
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
