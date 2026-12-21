import Foundation

/// Dates as files write them, shown the
/// way the phone shows dates.
enum When {
  /// Time as written, wherever that was:
  /// a file's date names no place.
  private static let zone = TimeZone.gmt

  /// How EXIF writes a date and time,
  /// each digit as 0.
  private static let exif =
    "0000:00:00 00:00:00"
  /// How ISO 8601 does, up to its seconds.
  private static let iso =
    "0000-00-00T00:00:00"
  /// What ISO 8601 says of the time zone
  /// after that, if anything.
  private static let zones: Set = [
    "", "Z", "+00", "-00", "+0000",
    "-0000", "+00:00", "-00:00",
  ]

  /// `text` as a date and time in the
  /// phone's language (e.g. "Jan 15, 2026
  /// at 9:41 AM"), if all of it is
  /// written as EXIF ("2026:01:15
  /// 09:41:00") or ISO 8601
  /// ("2026-01-15T09:41:00.5+01:00")
  /// does and names a real date and
  /// time; otherwise as it is.
  static func shown(
    _ text: String
  ) -> String {
    let numbers = text.split {
      !$0.isNumber
    }
    .prefix(6)
    .compactMap { Int($0) }
    guard isDate(text), numbers.count == 6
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
      minute: numbers[4],
      second: numbers[5]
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

  /// Whether all of `text` is shaped as
  /// EXIF or ISO 8601 writes a date and
  /// time (ISO 8601 with or without a
  /// fraction of a second and a zone, of
  /// hours under 24 and minutes under
  /// 60).
  private static func isDate(
    _ text: String
  ) -> Bool {
    let shape = String(text.map {
      $0.isASCII && $0.isNumber ? "0" : $0
    })
    guard shape != exif else {
      return true
    }
    guard shape.hasPrefix(iso) else {
      return false
    }
    var rest = shape.dropFirst(iso.count)
    if rest.hasPrefix(".0") {
      rest = rest.dropFirst()
        .drop { $0 == "0" }
    }
    let offset = text.suffix(rest.count)
      .filter(\.isNumber)
    let hours = Int(offset.prefix(2)) ?? 0
    let minutes = Int(offset.dropFirst(2))
      ?? 0
    return zones.contains(String(rest))
      && hours < 24 && minutes < 60
  }
}
