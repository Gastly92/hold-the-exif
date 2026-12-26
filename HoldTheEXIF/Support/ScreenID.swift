/// Every screen (and screen state) in the
/// app. UI tests open each one directly with
/// `-uiTesting -showScreen <rawValue>` and
/// run the localization check on all of
/// them; snapshot tests show each one.
/// `ScreenHost` shows each case.
///
/// Also compiled into the UI test target
/// (see `project.yml`), so the tests always
/// loop over the full list. Adding a screen:
/// add a case here and show it in
/// `ScreenHost`; CI (`check-screens.sh`)
/// fails if a view in `Views/Screens/` isn't
/// shown there. `Sendable` is declared
/// here, in its own file, as Swift needs
/// for screen jumps (`Jumpable`, in
/// `AppLaunch.swift`, which only the app
/// compiles).
enum ScreenID: String, CaseIterable,
  Sendable {
  case start, formats, opening
  case openingVideo
  case photo, plainPhoto, turned, details
  case copy, plainCopy, unchecked
  case heicPhoto, heicCopy, heicDetails
  case pngPhoto, pngDetails
  /// A Live Photo's still, and its copy.
  case livePhoto, liveCopy
  case unsupported, damaged
  /// A copy that couldn't be saved, with
  /// Try Again.
  case notSaved
  /// Several photos: being cleaned, all
  /// passed, and some failed; and a photo
  /// with a video.
  case cleaning, batch, batchMixed
  case batchVideo, batchFailed
  case making, checking
  /// A video, its copy and its boxes.
  case video, videoCopy, videoDetails
  /// The Share extension: a shared photo,
  /// with Done to close the sheet, and
  /// Supported Files without its links.
  case shared, sharedFormats
}
