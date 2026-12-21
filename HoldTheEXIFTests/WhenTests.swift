@testable import HoldTheEXIF
import XCTest

/// Dates shown the way the phone does.
final class WhenTests: XCTestCase {
  /// EXIF's and ISO 8601's dates, at the
  /// time they say, wherever that was.
  func testShowsDatesAsThePhoneDoes() {
    let exif = When.shown(
      "2026:01:15 09:41:00"
    )
    let parts = ["Jan", "15", "2026", "9:41"]
    for part in parts {
      XCTAssertTrue(exif.contains(part))
    }
    XCTAssertFalse(exif.contains(":01:"))
    let iso = When.shown(
      "2024-05-01T10:00:00+0200"
    )
    for part in ["May", "2024", "10:00"] {
      XCTAssertTrue(iso.contains(part))
    }
    // With a fraction of a second, a
    // zone, both or neither.
    let same = When.shown(
      "2024-05-01T10:00:00"
    )
    let others = [
      "2024-05-01T10:00:00Z",
      "2024-05-01T10:00:00.25",
      "2024-05-01T10:00:00.250-07:00",
      "2024-05-01T10:00:00+02",
      "2024-05-01T10:00:00+23:59",
      "2024-05-01T10:00:00-0000",
    ]
    for other in others {
      XCTAssertEqual(When.shown(other), same)
    }
    XCTAssertEqual(iso, same)
  }

  /// Anything else stays as written.
  func testLeavesOtherTextAsItIs() {
    let texts = [
      "",
      "Last spring",
      "2026",
      "2026-01-15",
      "2026:13:45 09:41:00",
      "2026:01:15 25:41:00",
      "v2026:01:15 09:41:00",
      "20260:1:15 09:41:00",
      "    :  :     :  :  ",
      "2026:01:15 09:41:00 edited",
      "Shot 2026:01:15 09:41:00",
      "2026:01:15 09:41:61",
      "2026:01:15 09:41",
      "2026-01-15 09:41:00",
      "2026-01-15T09:41:00+1",
      "2026-01-15T09:41:00+02:99",
      "2026-01-15T09:41:00-2500",
      "2026-01-15T09:41:00.5+24",
      "2026-01-15T09:41:00.Z",
      "2026-01-15T09:41:00 UTC",
      "٢٠٢٦:٠١:١٥ ٠٩:٤١:٠٠",
    ]
    for text in texts {
      XCTAssertEqual(When.shown(text), text)
    }
  }
}
