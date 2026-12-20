import Foundation
import UniformTypeIdentifiers

/// A photo another app shares with the
/// Share extension, as that app supplies
/// it. On the main actor, as its items
/// (`NSItemProvider`) aren't `Sendable`.
@MainActor
struct SharedPhoto: PhotoSource {
  /// The types to ask for, best first: the
  /// ones the app opens (HEIC first, as a
  /// HEIC's JPEG is a conversion), then any
  /// image, opened to say it isn't
  /// supported.
  private static let types: [UTType] = [
    .heic, .jpeg, .image,
  ]

  /// Part of a Live Photo's type names
  /// (e.g. com.apple.live-photo).
  private static let live = "live-photo"

  let providers: [NSItemProvider]

  init(providers: [NSItemProvider]) {
    self.providers = providers
  }

  /// The photo in the items shared.
  init(items: [NSExtensionItem]) {
    self.init(
      providers: items.flatMap {
        $0.attachments ?? []
      }
    )
  }

  /// The items shared that hold an image.
  private var images: [NSItemProvider] {
    providers.filter { $0.gives(.image) }
  }

  /// The items shared that hold an image
  /// or a movie.
  private var media: [NSItemProvider] {
    providers.filter {
      $0.gives(.image)
        || $0.gives(.audiovisualContent)
    }
  }

  /// Whether it's a Live Photo: named so,
  /// or one item holding both its picture
  /// and its movie (a separate video isn't
  /// its motion). A copy of the picture
  /// alone leaves out the motion.
  var isLivePhoto: Bool {
    let named = providers.contains {
      $0.registeredTypeIdentifiers
        .contains { $0.contains(Self.live) }
    }
    let paired = images.contains {
      $0.gives(.audiovisualContent)
    }
    return named || paired
  }

  /// The video shared, if it was shared
  /// on its own (not a Live Photo's
  /// motion).
  private var movie: NSItemProvider? {
    guard images.isEmpty, media.count == 1,
      !isLivePhoto
    else { return nil }
    return media.first { $0.gives(.movie) }
  }

  /// Each photo shared, apart, to clean
  /// several, or a video on its own;
  /// refused if a video comes with others
  /// (one item holding a picture and a
  /// movie is a Live Photo, not a video).
  var photos: Result<[Self], Problem> {
    let found = images
    guard media.count == found.count
      || movie != nil
    else { return .failure(.withVideo) }
    guard !found.isEmpty else {
      return .success([self])
    }
    return .success(found.map {
      Self(providers: [$0])
    })
  }

  /// The photo, or the video shared on its
  /// own, kept in the app's folder.
  func pick() async throws -> Pick? {
    guard let movie else {
      return try await photo()
        .map(Pick.photo)
    }
    let kept = await Self.keep(movie)
    return .video(try kept.get())
  }

  /// The photo in its item's best type (a
  /// Live Photo's still alone), unless a
  /// Live Photo has no still or it's too
  /// big (none: nothing shared is an
  /// image). For one photo: `photos` splits
  /// several.
  func photo() async throws -> Picked? {
    guard let image = images.first,
      let type = Self.types.first(
        where: image.gives
      )
    else {
      if isLivePhoto {
        throw Problem.livePhoto
      }
      return nil
    }
    let read = await Self.read(
      type, from: image
    )
    return Picked(
      bytes: try read.get(),
      isLive: isLivePhoto
    )
  }

  /// The video `provider` gives, kept in
  /// the app's folder before the provider
  /// deletes its file.
  private static func keep(
    _ provider: NSItemProvider
  ) async -> Result<URL, Problem> {
    await withCheckedContinuation { done in
      _ = provider.loadFileRepresentation(
        for: .movie,
        openInPlace: false
      ) { url, _, _ in
        let kept = url.flatMap {
          try? Videos.keep($0)
        }
        done.resume(
          returning: kept.map {
            .success($0)
          } ?? .failure(.unreadable)
        )
      }
    }
  }

  /// The file `provider` gives as `type`,
  /// read before the provider deletes it,
  /// with its size checked first.
  private static func read(
    _ type: UTType,
    from provider: NSItemProvider
  ) async -> Result<[UInt8], Problem> {
    await withCheckedContinuation { done in
      _ = provider.loadFileRepresentation(
        for: type,
        openInPlace: false
      ) { url, _, _ in
        let read = url.map(Session.readNow)
        done.resume(
          returning: read
            ?? .failure(.unreadable)
        )
      }
    }
  }
}

extension NSItemProvider {
  /// Whether it gives `type`, or a type
  /// that conforms to it.
  func gives(_ type: UTType) -> Bool {
    hasItemConformingToTypeIdentifier(
      type.identifier
    )
  }
}
