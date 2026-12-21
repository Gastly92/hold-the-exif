import Foundation

extension Kind {
  /// Whether it can show who took the
  /// photo or where: a place, or names
  /// and serial numbers.
  var isSensitive: Bool {
    [.location, .identity].contains(self)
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
      return String(localized: """
        \(count) kinds of hidden data
        """)
    }
    return String(localized: """
      \(count) kinds of hidden data, \
      including where it was taken
      """)
  }
}
