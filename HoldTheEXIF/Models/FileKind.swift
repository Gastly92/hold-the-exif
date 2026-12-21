import Foundation

/// A file type, told from a file's first
/// bytes rather than its name.
enum FileKind: Equatable {
  case jpeg, heic, png, gif, tiff, webp
  case video, unknown

  /// Video brands in an ISO media file.
  private static let movies: Set<String> = [
    "qt  ", "isom", "iso2", "mp41", "mp42",
    "avc1", "M4V ", "3gp4", "3gp5",
  ]
  /// HEIF image brands.
  private static let heif: Set<String> = [
    "heic", "heix", "heim", "heis", "hevc",
    "mif1", "msf1", "avif",
  ]

  /// Each format's own name: the same in
  /// every language.
  private static let names: [
    Self: String
  ] = [
    .jpeg: "JPEG", .heic: "HEIC",
    .png: "PNG", .gif: "GIF",
    .tiff: "TIFF", .webp: "WebP",
  ]

  /// TIFF's headers, little- and
  /// big-endian.
  private static let tiffHeads = [
    "II*\0", "MM\0*",
  ]

  init(_ bytes: [UInt8]) {
    let head = Array(bytes.prefix(12))
    func text(
      _ range: Range<Int>
    ) -> String {
      guard head.count >= range.upperBound
      else { return "" }
      return String(
        bytes: head[range],
        encoding: .isoLatin1
      ) ?? ""
    }
    let tag = text(0..<4)
    let brand = text(8..<12)
    let jpeg: [UInt8] = [0xFF, 0xD8, 0xFF]
    if head.starts(with: jpeg) {
      self = .jpeg
    } else if text(4..<8) == "ftyp" {
      self = Self.media(brand)
    } else if tag == "\u{89}PNG" {
      self = .png
    } else if tag == "GIF8" {
      self = .gif
    } else if Self.tiffHeads.contains(tag) {
      self = .tiff
    } else if tag + brand == "RIFFWEBP" {
      self = .webp
    } else {
      self = .unknown
    }
  }

  /// The format's own name, e.g. "PNG".
  var name: String? { Self.names[self] }

  /// An ISO media file, by its brand.
  private static func media(
    _ brand: String
  ) -> Self {
    if heif.contains(brand) {
      return .heic
    }
    return movies.contains(brand)
      ? .video : .unknown
  }
}
