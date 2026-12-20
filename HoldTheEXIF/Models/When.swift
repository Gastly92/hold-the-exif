import Foundation

/// Dates as files write them, shown the
/// way the phone shows dates.
enum When {
  /// Time as written, wherever that was:
  /// a file's date names no place.
  private static let zone = TimeZone.gmt

  /// `text` as a date and time in the
  /// phone's language (e.g. "Jan 15, 2026
  /// at 9:41 AM"), if it's written as
  /// EXIF ("2026:01:15 09:41:00") or ISO
  /// 8601 ("2026-01-15T09:41:00+0100")
  /// does; otherwise as it is.
  static func shown(
    _ text: String
  ) -> String {
    let parts = text.split {
      !$0.isASCII || !$0.isNumber
    }
    let sizes = parts.prefix(5).map(\.count)
    let numbers = parts.prefix(5)
      .compactMap { Int($0) }
    guard sizes == [4, 2, 2, 2, 2],
      text.first?.isNumber == true,
      numbers.count == 5
    else { return text }
    var calendar = Calendar(
      identifier: .gregorian
    )
    calendar.timeZone = zone
    let written = DateComponents(
      calendar: calendar,
      year: numbers[0],
      month: numbers[1],
      day: numbers[2],
      hour: numbers[3],
      minute: numbers[4]
    )
    guard written.isValidDate,
      let date = written.date
    else { return text }
    return date.formatted(
      Date.FormatStyle(
        date: .abbreviated,
        time: .shortened,
        timeZone: zone
      )
    )
  }
}
