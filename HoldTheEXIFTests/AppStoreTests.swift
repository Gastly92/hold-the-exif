@testable import HoldTheEXIF
import Posters
import SwiftUI
import XCTest

/// The App Store screenshots
/// (`AppStoreShots`), from the same screens
/// as the snapshots. The images in
/// `__Snapshots__/AppStoreTests/` are the
/// ones to upload. Search results show the
/// first three, so put the strongest first.
@MainActor
final class AppStoreTests: XCTestCase {
  /// The icon's colors (`app-icon.sh`),
  /// violet at the top so white text on it
  /// reads well.
  private static let colors = [
    Color(
      red: 0.545, green: 0.173, blue: 0.961
    ),
    Color(red: 0, green: 0.706, blue: 0.941),
  ]

  func testScreenshots() throws {
    guard try SnapshotOS.matches() else {
      return
    }
    let photo = TestScreens.page(.photo)
    let copy = TestScreens.page(.copy)
    // Broken by hand: `Poster` fills the
    // first line, which left one word on
    // the second.
    let see = "See what a photo\ngives away"
    let share =
      "Share a checked,\nclean copy"
    try AppStoreShots.check(
      [
        Shot(
          name: "1-inspect",
          caption: see,
          view: photo
        ),
        Shot(
          name: "2-clean",
          caption: share,
          view: copy,
          dark: true
        ),
      ],
      colors: Self.colors
    )
  }

  /// A poster that couldn't be drawn fails
  /// the test, and what stands in for it
  /// is never kept as the image.
  func testUndrawnPosterFails() throws {
    let png = FileManager.default
      .temporaryDirectory
      .appending(path: "undrawn.png")
    let size = try XCTUnwrap(
      PosterSize.all.first
    )
    try XCTExpectFailure("No poster") {
      let image = AppStoreShots.drawn(nil)
      try XCTUnwrap(image.pngData())
        .write(to: png)
      try AppStoreShots.verify(
        "undrawn",
        at: png,
        size: size
      )
    }
    XCTAssertFalse(
      FileManager.default.fileExists(
        atPath: png.path
      )
    )
  }
}
