import Foundation

/// The phone's free storage, checked before
/// a file is written: cleaning many files
/// stops with a clear answer, not a full
/// phone.
enum Storage {
  /// Left free whatever is written: 100 MB,
  /// so iOS and other apps keep working.
  static let reserve = 100_000_000

  /// iOS's count of free bytes for work
  /// the user asked for, with what it can
  /// clear to make room (its name is too
  /// long to indent).
  private static var key: URLResourceKey {
.volumeAvailableCapacityForImportantUsageKey
  }

  /// Free bytes where temporary files go,
  /// if iOS says.
  static func free() -> Int? {
    let keys: Set<URLResourceKey> = [
      key, .volumeAvailableCapacityKey,
    ]
    let found = try? FileManager.default
      .temporaryDirectory
      .resourceValues(forKeys: keys)
      .allValues
    return free(
      forUser: found?[key] as? Int,
      now: found?[
        .volumeAvailableCapacityKey
      ] as? Int
    )
  }

  /// The free bytes to go by: iOS's count
  /// for the user's work, or what's free
  /// right `now` where it gives none (zero,
  /// on some simulators).
  static func free(
    forUser: Int?,
    now: Int?
  ) -> Int? {
    guard let forUser, forUser > 0 else {
      return now
    }
    return forUser
  }

  /// Refuses (`Problem.noSpace`) unless
  /// `size` bytes fit in `free` with the
  /// reserve left. Unknown free storage
  /// refuses nothing: writing then says.
  static func check(
    _ size: Int,
    free: Int?
  ) throws {
    guard let free else {
      return
    }
    guard size + reserve <= free else {
      throw Problem.noSpace
    }
  }
}
