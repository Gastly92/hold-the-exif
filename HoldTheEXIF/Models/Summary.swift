import Foundation

extension Kind {
  /// Whether it can show who took the
  /// photo, where or when, or what the
  /// picture looked like before an edit:
  /// a place, a date, names and serial
  /// numbers, or an embedded thumbnail.
  var isSensitive: Bool {
    [
      .location, .date, .identity,
      .thumbnail,
    ].contains(self)
  }
}

extension Inspection {
  /// What a clean copy removes, in one
  /// line, or nil if there's nothing to
  /// remove (what's kept doesn't count).
  var summary: String? {
    let removed = findings.filter {
      !$0.kind.isKept
    }
    let count = removed.count
    guard !removed.isEmpty else {
      return nil
    }
    guard has(.location) else {
      return sensitive(removed)
    }
    return String(localized: """
      \(count) kinds of hidden data, \
      including location
      """)
  }

  /// The summary of `removed`, none of it
  /// the location: says so if any of it is
  /// sensitive.
  private func sensitive(
    _ removed: [Finding]
  ) -> String {
    let count = removed.count
    let flagged = removed.contains(
      where: \.kind.isSensitive
    )
    return flagged
      ? String(localized: """
        \(count) kinds of hidden data, \
        some sensitive
        """)
      : String(localized: """
        \(count) kinds of hidden data
        """)
  }
}
