import Foundation

/// What a clean copy shows when reopened,
/// next to the photo it came from: each
/// kind of data removed, kept or never
/// there, and whether the picture's bytes
/// are unchanged.
struct Report: Equatable {
  /// What happened to one kind of data.
  enum Outcome: Equatable {
    /// In the photo, gone from the copy.
    case removed
    /// In neither.
    case absent
    /// Kept on purpose, unchanged.
    case kept
    /// Meant to go, but still in the copy.
    case remaining
    /// Meant to stay, but changed or gone.
    case lost
  }

  /// One kind of data and its outcome.
  struct Row: Equatable {
    let kind: Kind
    let outcome: Outcome
  }

  /// Every kind, in `Kind` order.
  let rows: [Row]
  /// Whether the copy's picture (tables,
  /// frame, scans) is byte for byte the
  /// photo's.
  let sameImage: Bool

  /// Compares the copy as reopened
  /// (`after`) with the photo (`before`).
  init(
    before: Inspection,
    after: Inspection
  ) {
    sameImage = before.file.imageBytes
      == after.file.imageBytes
    rows = Kind.allCases.map {
      Row(
        kind: $0,
        outcome: Self.outcome(
          $0, before: before, after: after
        )
      )
    }
  }

  /// Whether the copy is checked clean:
  /// none of the metadata it reads left
  /// (but what it keeps), everything kept
  /// intact, the same picture.
  var isClean: Bool {
    sameImage && !rows.contains {
      [.remaining, .lost]
        .contains($0.outcome)
    }
  }

  /// The kinds with `outcome`.
  func kinds(_ outcome: Outcome) -> [Kind] {
    rows.filter { $0.outcome == outcome }
      .map(\.kind)
  }

  private static func outcome(
    _ kind: Kind,
    before: Inspection,
    after: Inspection
  ) -> Outcome {
    let was = before.has(kind)
    let still = after.has(kind)
    guard kind.isKept else {
      guard !still else {
        return .remaining
      }
      return was ? .removed : .absent
    }
    guard was else {
      return still ? .remaining : .absent
    }
    let same = kind == .colorProfile
      ? profile(before) == profile(after)
      : before.exif?.orientation
        == after.exif?.orientation
    return still && same ? .kept : .lost
  }

  /// The color profile's bytes, in order.
  private static func profile(
    _ photo: Inspection
  ) -> [[UInt8]] {
    photo.file.segments
      .filter { Role($0) == .colorProfile }
      .map(\.payload)
  }
}
