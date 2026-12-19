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

  /// Whether it's a Live Photo, named so
  /// or a picture shared with a movie: a
  /// copy of the picture alone leaves out
  /// the motion.
  var isLivePhoto: Bool {
    let named = providers.contains {
      $0.registeredTypeIdentifiers
        .contains { $0.contains(Self.live) }
    }
    let movie = providers.contains {
      $0.gives(.audiovisualContent)
    }
    return named || movie && !images.isEmpty
  }

  /// The photo in its item's best type (a
  /// Live Photo's still alone), unless it's
  /// more than one photo, a Live Photo with
  /// no still, or too big (none: nothing
  /// shared is an image).
  func photo() async throws -> Picked? {
    let found = images
    guard found.count < 2 else {
      throw Problem.severalPhotos
    }
    guard let image = found.first,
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
