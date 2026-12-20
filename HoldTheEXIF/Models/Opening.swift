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

/// Why a photo couldn't be opened or
/// cleaned, as the app explains it.
enum Problem: Error, Equatable {
  /// Not a JPEG, HEIC or PNG: another
  /// format.
  case unsupported(FileKind)
  /// Starts like a JPEG, HEIC or PNG but is
  /// damaged.
  case damaged
  /// Bigger than `Opening.limit` or
  /// `Opening.pixelLimit`.
  case tooLarge
  /// A HEIC needs a property the app
  /// doesn't know to be shown, so a copy
  /// couldn't be checked.
  case unknownPart
  /// A Live Photo shared from another app
  /// without its still picture.
  case livePhoto
  /// More than `Opening.batchLimit` photos
  /// and videos at once.
  case tooMany
  /// A video whose structure couldn't be
  /// read, or that's split in fragments.
  case damagedVideo
  /// A video bigger than
  /// `Opening.videoLimit`.
  case videoTooLarge
  /// The file couldn't be read.
  case unreadable
  /// The copy couldn't be saved.
  case notSaved
  /// The copy couldn't be read back to
  /// check it.
  case unchecked

  var title: String {
    switch self {
    case .unsupported:
      String(
        localized: "Not a supported photo"
      )
    case .damaged:
      String(
        localized: "This photo is damaged"
      )
    case .tooLarge:
      String(
        localized: "This file is too big"
      )
    case .unknownPart:
      String(
        localized: "Can't check this photo"
      )
    case .livePhoto:
      String(localized: """
        Can't open this Live Photo
        """)
    case .damagedVideo:
      String(
        localized: "Can't read this video"
      )
    case .videoTooLarge:
      String(
        localized: "This video is too big"
      )
    case .tooMany:
      String(
        localized: "Too many at once"
      )
    case .unreadable:
      String(
        localized: "Couldn't open the file"
      )
    case .notSaved, .unchecked:
      String(
        localized: "Couldn't make a copy"
      )
    }
  }

  var message: String {
    switch self {
    case .unsupported(let kind):
      Self.unsupported(kind)
    case .damaged:
      String(localized: """
        Part of the file is missing or \
        malformed, so it can't be checked. \
        Nothing was changed.
        """)
    case .tooLarge:
      String(localized: """
        Hold the EXIF opens photos up to \
        \(Opening.limitText) and \
        \(Opening.megapixels) megapixels. \
        Nothing was changed.
        """)
    case .unknownPart:
      String(localized: """
        This HEIC needs a part Hold the \
        EXIF doesn't know to show its \
        picture, so a clean copy couldn't \
        be checked. Nothing was changed.
        """)
    case .livePhoto:
      String(localized: """
        It was shared without a still \
        picture to clean. Choose it in Hold \
        the EXIF from Photos instead. \
        Nothing was changed.
        """)
    case .damagedVideo:
      String(localized: """
        Its structure couldn't be read, so \
        it can't be checked. Hold the EXIF \
        works with MOV and MP4 videos as \
        cameras and phones save them. \
        Nothing was changed.
        """)
    case .videoTooLarge:
      String(localized: """
        Hold the EXIF opens videos up to \
        \(Opening.videoLimitText). Nothing \
        was changed.
        """)
    case .tooMany:
      String(localized: """
        Hold the EXIF cleans up to \
        \(Opening.batchLimit) photos and \
        videos at a time. Choose fewer and \
        try again. Nothing was changed.
        """)
    case .unreadable:
      String(localized: """
        The photo couldn't be read. Try \
        choosing it again.
        """)
    case .notSaved:
      String(localized: """
        The copy couldn't be saved on your \
        iPhone. Free up some storage and \
        try again. Your photo wasn't \
        changed.
        """)
    case .unchecked:
      String(localized: """
        The copy couldn't be read back to \
        check it, so it isn't offered. \
        Your photo wasn't changed.
        """)
    }
  }

  private static func unsupported(
    _ kind: FileKind
  ) -> String {
    if kind == .video {
      return String(localized: """
        This video came in as a photo, so \
        it wasn't opened. Choose it again \
        from Photos or Files.
        """)
    }
    guard let name = kind.name else {
      return String(localized: """
        This file type isn't supported. \
        Hold the EXIF works with JPEG, HEIC \
        and PNG photos for now.
        """)
    }
    return String(localized: """
      This is a \(name) file. Hold the EXIF \
      works with JPEG, HEIC and PNG photos \
      for now.
      """)
  }
}

/// Opens a photo's bytes: checks the size
/// and type, then reads it.
enum Opening {
  /// The biggest file opened: 50 MB.
  static let limit = 50_000_000
  /// The most photos cleaned at once.
  static let batchLimit = 20
  /// The biggest video opened: 4 GB.
  static let videoLimit = 4_000_000_000
  /// `videoLimit` for people, e.g. "4 GB".
  static var videoLimitText: String {
    ByteCountFormatter.string(
      fromByteCount: Int64(videoLimit),
      countStyle: .file
    )
  }
  /// The most pixels opened: 100 million,
  /// twice what an iPhone camera takes, so
  /// checking a picture stays quick.
  static let pixelLimit = 100_000_000
  /// `pixelLimit` in millions.
  static var megapixels: Int {
    pixelLimit / 1_000_000
  }
  /// `limit` for people, e.g. "50 MB".
  static var limitText: String {
    ByteCountFormatter.string(
      fromByteCount: Int64(limit),
      countStyle: .file
    )
  }

  /// A photo read, and how many pixels
  /// its picture has.
  private typealias Opened = (
    photo: Inspection, pixels: Int
  )

  /// `bytes` inspected, or why not.
  static func inspect(
    _ bytes: [UInt8]
  ) -> Result<Inspection, Problem> {
    guard bytes.count <= limit else {
      return .failure(.tooLarge)
    }
    let found: Result<Opened, Problem>
    switch FileKind(bytes) {
    case .jpeg:
      found = jpeg(bytes)
    case .heic:
      found = heif(bytes)
    case .png:
      found = png(bytes)
    case let kind:
      return .failure(.unsupported(kind))
    }
    return found.flatMap {
      $0.pixels <= pixelLimit
        ? .success($0.photo)
        : .failure(.tooLarge)
    }
  }

  /// A JPEG with a picture, and how many
  /// pixels it has.
  private static func jpeg(
    _ bytes: [UInt8]
  ) -> Result<Opened, Problem> {
    let file = try? JPEGFile(bytes: bytes)
    guard let file, file.hasPicture else {
      return .failure(.damaged)
    }
    return .success(
      (Inspection(file: file), file.pixels)
    )
  }

  /// A PNG with a picture the app can
  /// show, and how many pixels it has.
  private static func png(
    _ bytes: [UInt8]
  ) -> Result<Opened, Problem> {
    let file = try? PNGFile(bytes: bytes)
    guard let file, file.hasPicture else {
      return .failure(.damaged)
    }
    guard file.pixels <= pixelLimit else {
      return .failure(.tooLarge)
    }
    return .success(
      (Inspection(png: file), file.pixels)
    )
  }

  /// A HEIF photo with a picture of a
  /// known size, and how many pixels it
  /// has; refused if showing it needs a
  /// property the app doesn't know.
  private static func heif(
    _ bytes: [UInt8]
  ) -> Result<Opened, Problem> {
    let file = try? HEIFFile(bytes: bytes)
    guard let file, file.hasPicture,
      let pixels = file.pixels
    else { return .failure(.damaged) }
    guard !file.needsUnknown else {
      return .failure(.unknownPart)
    }
    return .success(
      (Inspection(heif: file), pixels)
    )
  }
}

extension Opening {
  /// The video `source` reads, saved at
  /// `url`, inspected, or why not.
  static func video(
    _ source: some ByteSource,
    at url: URL
  ) -> Result<Inspection, Problem> {
    guard source.size <= videoLimit else {
      return .failure(.videoTooLarge)
    }
    do {
      let file = try VideoFile(source)
      let mark = try file.fingerprint(
        source
      )
      return .success(Inspection(
        video: file,
        at: url,
        fingerprint: mark
      ))
    } catch {
      return .failure(.damagedVideo)
    }
  }
}
