import Foundation

/// What a segment is for, read from its
/// marker and how its payload starts.
enum Role: Equatable {
  case jfif, exif, xmp, colorProfile, iptc
  case adobe, comment, jfifThumbnail
  case otherApp, image, thumbnail
  /// A video's parts: its picture and
  /// sound, timed metadata, and the boxes
  /// that organize them.
  case media, timed, structure

  private static let xmpID = Array(
    "http://ns.adobe.com/xap/1.0/".utf8
  ) + [0]
  private static let moreXMPID = Array(
    "http://ns.adobe.com/xmp/extension/".utf8
  ) + [0]
  private static let iccID = Array(
    "ICC_PROFILE".utf8
  ) + [0]
  private static let photoshopID = Array(
    "Photoshop 3.0".utf8
  ) + [0]

  init(_ segment: JPEGFile.Segment) {
    let has = segment.starts(with:)
    switch segment.marker {
    case 0xE0 where has(Array("JFIF".utf8)):
      self = .jfif
    case 0xE0 where has(Array("JFXX".utf8)):
      self = .jfifThumbnail
    case 0xE1 where has(Exif.prefix):
      self = .exif
    case 0xE1 where has(Self.xmpID),
      0xE1 where has(Self.moreXMPID):
      self = .xmp
    case 0xE2 where has(Self.iccID):
      self = .colorProfile
    case 0xED where has(Self.photoshopID):
      self = .iptc
    case 0xEE where has(Array("Adobe".utf8)):
      self = .adobe
    case 0xFE:
      self = .comment
    default:
      self = segment.isApp
        ? .otherApp : .image
    }
  }

  /// Needed to show the picture as it was:
  /// the JFIF header, the color profile and
  /// Adobe's color transform, and the image
  /// itself. Everything else is metadata.
  var isNeeded: Bool {
    [.jfif, .colorProfile, .adobe, .image]
      .contains(self)
  }
}

/// Something a photo can carry, in the
/// order the app lists them.
enum Kind: CaseIterable {
  case location, date, camera, lens
  case identity, software, thumbnail
  case otherExif, xmp, iptc, comment
  case otherData, trailer
  /// Kept: they change how it looks.
  case orientation, colorProfile

  /// Kept in the copy, as they change how
  /// the picture looks.
  var isKept: Bool {
    [.orientation, .colorProfile]
      .contains(self)
  }
}

/// How much of something a photo carries.
enum Detail: Equatable {
  /// Text as stored, e.g. a camera name.
  case text(String)
  /// A GPS position.
  case place(Coordinate)
  /// A number of fields or segments.
  case count(Int)
  /// A number of bytes.
  case bytes(Int)
  /// An EXIF orientation, 2 to 8.
  case turned(Int)
}

/// One kind of data a photo carries.
struct Finding: Equatable {
  let kind: Kind
  let detail: Detail
}

/// What's in a photo: each kind of data it
/// carries, and its parts.
struct Inspection: Equatable {
  /// The photo as read.
  enum Source: Equatable {
    case jpeg(JPEGFile)
    case heif(HEIFFile)
    /// A video, and where it's saved.
    case video(VideoFile, URL)
  }

  /// A picture as stored: a JPEG's tables,
  /// frame and scans, or a HEIF picture.
  enum Stored: Equatable {
    case jpeg([UInt8])
    case heif(HEIFFile.Picture)
    /// A video's fingerprint
    /// (`VideoFile.fingerprint`).
    case video([UInt8])
  }

  /// One segment (JPEG) or item or box
  /// (HEIF), for the technical view.
  struct Part: Equatable {
    /// Its standard short name, e.g. "APP1"
    /// or "Exif".
    let name: String
    let role: Role
    /// Its data, in bytes.
    let size: Int
  }

  /// What the format holds, read before
  /// it's sorted into kinds.
  struct Reading {
    let parts: [Part]
    let exif: Exif?
    /// The EXIF orientation it's shown
    /// with, 1 to 8.
    let turn: Int
    /// How many there are of the kinds the
    /// EXIF data doesn't say (a thumbnail
    /// in it adds one).
    let counts: [Kind: Int]
    let picture: Stored
    let profiles: [[UInt8]]
    let trailer: Int
  }

  /// EXIF tags sorted into kinds; the rest
  /// count as other EXIF data.
  private static let tags: [
    Kind: Set<UInt16>
  ] = [
    .date: [
      0x0132, 0x9003, 0x9004, 0x9010, 0x9011,
      0x9012, 0x9290, 0x9291, 0x9292,
    ],
    .camera: [0x010F, 0x0110],
    .lens: [0xA433, 0xA434],
    .identity: [
      0x013B, 0x8298, 0xA420, 0xA430, 0xA431,
      0xA435,
    ],
    .software: [0x0131],
  ]

  let source: Source
  /// Every kind of data found, in `Kind`
  /// order.
  let findings: [Finding]
  let parts: [Part]
  /// The EXIF fields, if any.
  let exif: Exif?
  /// The EXIF orientation the picture is
  /// shown with, 1 to 8.
  let turn: Int
  /// The picture as stored, which a clean
  /// copy keeps byte for byte.
  let picture: Stored
  /// Each color profile's bytes, in order.
  let profiles: [[UInt8]]
  /// Bytes after the end of the image.
  let trailer: Int

  init(file: JPEGFile) {
    self.init(.jpeg(file), Reading(file))
  }

  init(heif: HEIFFile) {
    self.init(.heif(heif), Reading(heif))
  }

  /// A video at `url`, read as `file`, with
  /// its picture and sound's fingerprint.
  init(
    video file: VideoFile,
    at url: URL,
    fingerprint: [UInt8]
  ) {
    source = .video(file, url)
    parts = file.parts
    exif = nil
    turn = file.turn
    picture = .video(fingerprint)
    profiles = []
    trailer = 0
    let all = Kind.allCases
    findings = all.compactMap { kind in
      file.detail(kind).map {
        Finding(kind: kind, detail: $0)
      }
    }
  }

  private init(
    _ source: Source,
    _ read: Reading
  ) {
    self.source = source
    parts = read.parts
    exif = read.exif
    turn = read.turn
    picture = read.picture
    profiles = read.profiles
    trailer = read.trailer
    let all = Kind.allCases
    findings = all.compactMap { kind in
      Self.detail(kind, read).map {
        Finding(kind: kind, detail: $0)
      }
    }
  }

  /// The file type, e.g. JPEG.
  var kind: FileKind {
    switch source {
    case .jpeg:
      .jpeg
    case .heif:
      .heic
    case .video:
      .video
    }
  }

  /// The video, if it's one.
  var video: VideoFile? {
    guard case .video(let file, _) = source
    else { return nil }
    return file
  }

  /// Whether the photo carries `kind`.
  func has(_ kind: Kind) -> Bool {
    findings.contains { $0.kind == kind }
  }

  /// How much of `kind` there is, or nil
  /// if there's none.
  private static func detail(
    _ kind: Kind,
    _ read: Reading
  ) -> Detail? {
    let ifd1 = read.exif?.entries.contains {
      $0.place == .thumbnail
    } ?? false
    let extra = kind == .thumbnail && ifd1
    let count = read.counts[kind, default: 0]
      + (extra ? 1 : 0)
    switch kind {
    case .trailer:
      return read.trailer == 0
        ? nil : .bytes(read.trailer)
    case .orientation:
      return read.turn == 1
        ? nil : .turned(read.turn)
    case .xmp, .iptc, .comment, .otherData,
      .colorProfile, .thumbnail:
      return count == 0
        ? nil : .count(count)
    default:
      return read.exif.flatMap {
        exifDetail(kind, in: $0)
      }
    }
  }

  /// How much of `kind` the EXIF data
  /// holds, or nil if none.
  private static func exifDetail(
    _ kind: Kind,
    in exif: Exif
  ) -> Detail? {
    switch kind {
    case .location:
      let gps = exif.entries.filter {
        $0.place == .gps
      }
      if let place = exif.location {
        return .place(place)
      }
      return gps.isEmpty
        ? nil : .count(gps.count)
    case .otherExif:
      let sorted = tags.values.reduce(
        into: Set<UInt16>([0x0112])
      ) { $0.formUnion($1) }
      let rest = exif.entries.filter {
        [.main, .capture, .interop]
          .contains($0.place)
          && !sorted.contains($0.field.tag)
      }
      return rest.isEmpty
        ? nil : .count(rest.count)
    default:
      return named(kind, in: exif)
    }
  }

  /// The text of `kind`'s fields, joined
  /// (e.g. make and model), or how many
  /// there are if none is text.
  private static func named(
    _ kind: Kind,
    in exif: Exif
  ) -> Detail? {
    let wanted = tags[kind, default: []]
    let fields = exif.entries
      .map(\.field)
      .filter { wanted.contains($0.tag) }
    guard !fields.isEmpty else {
      return nil
    }
    let words = fields.compactMap(\.text)
      .map {
        $0.trimmingCharacters(
          in: .whitespaces
        )
      }
      .filter { !$0.isEmpty }
    let when = kind == .date
      ? taken(exif).map { [$0] } : nil
    let shown = when ?? unique(words)
    return shown.isEmpty || kind == .identity
      ? .count(fields.count)
      : .text(shown.joined(separator: " "))
  }

  /// When the photo was taken: the
  /// original time, else when it was
  /// digitized or last changed.
  private static func taken(
    _ exif: Exif
  ) -> String? {
    let places: [(UInt16, Exif.Place)] = [
      (0x9003, .capture),
      (0x9004, .capture),
      (0x0132, .main),
    ]
    return places.lazy
      .compactMap {
        exif.field($0.0, in: $0.1)?.text
      }
      .first { !$0.isEmpty }
  }

  /// `words` without repeats, in order.
  private static func unique(
    _ words: [String]
  ) -> [String] {
    words.reduce(into: []) {
      if !$0.contains($1) { $0.append($1) }
    }
  }
}
