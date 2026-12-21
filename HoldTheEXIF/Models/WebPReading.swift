import Foundation

extension WebPFile {
  /// Chunks that make up the picture or
  /// change how it looks: the extended
  /// header, pixels (lossy, lossless),
  /// transparency and animation.
  static let picture: Set<String> = [
    "VP8X", "VP8 ", "VP8L", "ALPH", "ANIM",
    "ANMF",
  ]
}

extension Role {
  /// What a WebP chunk is for, from its
  /// type.
  init(_ chunk: WebPFile.Chunk) {
    let roles: [String: Self] = [
      "ICCP": .colorProfile,
      "EXIF": .exif,
      "XMP ": .xmp,
    ]
    let image = WebPFile.picture
      .contains(chunk.type)
    let other = roles[chunk.type]
      ?? .otherApp
    self = image ? .image : other
  }
}

extension Inspection.Reading {
  /// What a WebP holds, from its chunks.
  init(_ file: WebPFile) {
    let chunks = file.chunks
    let roles = chunks.map(Role.init)
    // Some writers start it as a JPEG's.
    let found = chunks.lazy
      .filter { $0.type == "EXIF" }
      .compactMap {
        $0.data.starts(with: Exif.prefix)
          ? Exif(payload: $0.data)
          : Exif(
            payload: Exif.prefix + $0.data
          )
      }
      .first
    func count(_ role: Role) -> Int {
      roles.filter { $0 == role }.count
    }
    parts = zip(chunks, roles).map {
      Inspection.Part(
        name: $0.type,
        role: $1,
        size: $0.data.count
      )
    }
    exif = found
    turn = found?.orientation ?? 1
    // Other apps' chunks, in the file or
    // inside an animation's frames.
    let extras = chunks.flatMap(\.extras)
    counts = [
      .xmp: count(.xmp),
      .colorProfile: count(.colorProfile),
      .otherData: count(.otherApp)
        + extras.count,
    ]
    notes = [:]
    // The header's EXIF and XMP flags
    // aren't part of the picture, nor
    // what else a frame holds.
    picture = .webp(
      chunks.filter { Role($0) == .image }
        .map { $0.marked(exif: false).bare }
        .flatMap(\.bytes)
    )
    profiles = chunks
      .filter { $0.type == "ICCP" }
      .map(\.data)
    trailer = file.trailer.count
  }
}

extension Cleaner {
  /// `file` with only the chunks needed to
  /// show it as it was (`Role.isNeeded`),
  /// nothing after its end, a header that
  /// says so, and only pixels and
  /// transparency in an animation's
  /// frames. A turned picture gets
  /// an EXIF chunk holding only its
  /// orientation, so it stays upright.
  static func clean(
    _ file: WebPFile
  ) -> WebPFile {
    let turn = Inspection(webp: file).turn
    let kept = file.chunks
      .filter { Role($0).isNeeded }
      .map {
        $0.marked(exif: turn != 1).bare
      }
    guard turn != 1 else {
      return WebPFile(chunks: kept)
    }
    let payload = Exif.payload(
      orientation: turn
    )
    let exif = WebPFile.Chunk(
      type: "EXIF",
      data: Array(
        payload.dropFirst(Exif.prefix.count)
      )
    )
    // After the pixels, as WebP orders it.
    return WebPFile(chunks: kept + [exif])
  }
}
