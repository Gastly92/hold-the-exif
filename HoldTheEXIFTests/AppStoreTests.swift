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
/// The photo shown is `Scene.jpg`, a
/// made-up scene drawn by
/// `.github/app-scene.py`, with the
/// sample's metadata.
@MainActor
final class AppStoreTests: XCTestCase {
  private let folder = FileManager.default
    .temporaryDirectory
    .appending(path: UUID().uuidString)

  private var exports: Exports {
    Exports(folder: folder)
  }

  override func tearDown() {
    try? FileManager.default
      .removeItem(at: folder)
  }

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
    try AppStoreShots.check(
      shots(), colors: Self.colors
    )
  }

  /// The shots, strongest first. Captions
  /// are broken by hand: `Poster` fills
  /// the first line, which left one word
  /// on the second.
  private func shots() throws -> [Shot] {
    let photo = try photo()
    let copied = Session.copied(
      photo,
      Exporter.copy(
        of: photo.inspection, in: exports
      )
    )
    let several = try batch(photo)
    return [
      shot(
        "1-inspect",
        "See what a photo\ngives away",
        .photo(photo)
      ),
      shot(
        "2-clean",
        "Share a checked,\nclean copy",
        copied,
        dark: true
      ),
      shot(
        "3-batch",
        "Clean up to 20\nat once",
        .batch(several)
      ),
      Shot(
        name: "4-video",
        caption:
          "Videos too,\nnever re-encoded",
        view: TestScreens.page(.videoCopy),
        dark: true
      ),
      Shot(
        name: "5-private",
        caption:
          "Cleaned entirely\non your device",
        view: TestScreens.page(.start)
      ),
    ]
  }

  /// A shot of the screen `stage` shows.
  private func shot(
    _ name: String,
    _ caption: String,
    _ stage: Stage,
    dark: Bool = false
  ) -> Shot {
    Shot(
      name: name,
      caption: caption,
      view: TestScreens.page(
        stage, store: exports
      ),
      dark: dark
    )
  }

  /// The scene, opened as a photo picked
  /// in Files.
  private func photo() throws -> Photo {
    let scene = try scene()
    let opened = Session.opened(
      scene,
      name: ScreenID.sampleName,
      Checked.of(scene)
    )
    guard case .photo(let photo) = opened
    else { throw Problem.damaged }
    return photo
  }

  /// The drawn scene, with the sample
  /// photo's metadata.
  private func scene() throws -> [UInt8] {
    let url = try XCTUnwrap(
      Bundle(for: AppStoreTests.self).url(
        forResource: "Scene",
        withExtension: "jpg"
      )
    )
    let data = try Data(contentsOf: url)
    return SamplePhoto.tagged([UInt8](data))
  }

  /// Four cleaned together: `photo`, the
  /// HEIC and PNG samples, and the sample
  /// video.
  private func batch(
    _ photo: Photo
  ) throws -> [Cleaned] {
    let samples = [
      SamplePhoto.taggedHEIC,
      SamplePhoto.taggedPNG,
    ]
    let found = try [photo.inspection]
      + samples.map {
        try Checked.of($0).get().inspection
      }
    var all = found.enumerated().map {
      Cleaned(
        number: $0.offset + 1,
        named: $0.offset + 1,
        outcome: Exporter.copy(
          of: $0.element,
          in: exports,
          number: $0.offset + 1
        )
      )
    }
    let mixed = ScreenID.batchVideo
      .session(store: exports)
    let film = try XCTUnwrap(
      mixed.batch?.last
    )
    all.append(Cleaned(
      number: all.count + 1,
      named: 1,
      outcome: film.outcome,
      isVideo: true
    ))
    return all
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
