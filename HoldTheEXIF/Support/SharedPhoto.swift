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

  /// Whether it's a Live Photo: a copy of
  /// its picture alone would lose the
  /// motion.
  var isLivePhoto: Bool {
    providers.contains { provider in
      provider.registeredTypeIdentifiers
        .contains { $0.contains(Self.live) }
    }
  }

  /// The first item of the best type, and
  /// that type.
  private var best: (
    provider: NSItemProvider, type: UTType
  )? {
    for type in Self.types {
      let found = providers.first {
        $0.hasItemConformingToTypeIdentifier(
          type.identifier
        )
      }
      if let found {
        return (found, type)
      }
    }
    return nil
  }

  /// The photo's bytes, unless it's a Live
  /// Photo or too big (none: nothing shared
  /// is an image).
  func photoBytes()
    async throws -> [UInt8]? {
    if isLivePhoto {
      throw Problem.livePhoto
    }
    guard let best else {
      return nil
    }
    let read = await Self.read(
      best.type, from: best.provider
    )
    return try read.get()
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
