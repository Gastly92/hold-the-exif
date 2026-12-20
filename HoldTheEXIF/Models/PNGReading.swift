import Foundation

extension PNGFile {
  /// The keyword XMP is stored under.
  static let xmpKey = "XML:com.adobe.xmp"

  /// Text keywords (PNG's own) that say
  /// the same as EXIF fields; any other
  /// text counts as a comment.
  static let keywords: [String: Kind] = [
    "Creation Time": .date,
    "Software": .software,
    "Author": .identity,
    "Copyright": .identity,
    "Source": .camera,
  ]

  /// Chunks that make up the picture or
  /// change how it looks: its header,
  /// palette and pixels, transparency,
  /// color and gamma, pixel size, a
  /// background color and animation.
  static let picture: Set<String> = [
    "IHDR", "PLTE", "IDAT", "tRNS", "gAMA",
    "cHRM", "sRGB", "sBIT", "cICP", "mDCV",
    "cLLI", "cLLi", "bKGD", "pHYs", "acTL",
    "fcTL", "fdAT",
  ]
}

extension Role {
  /// What a PNG chunk is for, from its
  /// type (and a text chunk's keyword).
  init(_ chunk: PNGFile.Chunk) {
    if PNGFile.picture.contains(chunk.type) {
      self = .image
    } else if chunk.type == "iCCP" {
      self = .colorProfile
    } else if chunk.type == "eXIf" {
      self = .exif
    } else if let key = chunk.keyword {
      self = key == PNGFile.xmpKey
        ? .xmp : .comment
    } else {
      self = .otherApp
    }
  }
}

extension Inspection.Reading {
  /// What a PNG holds, from its chunks.
  init(_ file: PNGFile) {
    let chunks = file.chunks
    let roles = chunks.map(Role.init)
    let found = chunks
      .first { $0.type == "eXIf" }
      .flatMap {
        Exif(payload: Exif.prefix + $0.data)
      }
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
    let read = Self.notes(chunks)
    notes = read.notes
    counts = [
      .xmp: count(.xmp),
      .comment: read.comments,
      .colorProfile: count(.colorProfile),
      // tIME is read as a date.
      .otherData: count(.otherApp)
        - chunks.filter { $0.time != nil }
        .count,
    ]
    picture = .png(
      chunks.filter { Role($0) == .image }
        .flatMap(\.bytes)
    )
    profiles = chunks
      .filter { $0.type == "iCCP" }
      .map(\.data)
    trailer = file.trailer.count
  }

  /// Texts and times by kind (nil:
  /// compressed text), and how many other
  /// texts there are.
  private typealias Notes = (
    notes: [Kind: [String?]], comments: Int
  )

  /// What `chunks`' texts and times say.
  private static func notes(
    _ chunks: [PNGFile.Chunk]
  ) -> Notes {
    var notes: [Kind: [String?]] = [:]
    var comments = 0
    for chunk in chunks {
      if let time = chunk.time {
        notes[.date, default: []]
          .append(time)
      }
      guard let key = chunk.keyword,
        key != PNGFile.xmpKey
      else { continue }
      if let kind = PNGFile.keywords[key] {
        notes[kind, default: []]
          .append(chunk.text)
      } else {
        comments += 1
      }
    }
    return (notes, comments)
  }
}

extension Cleaner {
  /// `file` with only the chunks needed to
  /// show it as it was (`Role.isNeeded`)
  /// and nothing after its end. A turned
  /// picture gets an EXIF chunk holding
  /// only its orientation, so it stays
  /// upright.
  static func clean(
    _ file: PNGFile
  ) -> PNGFile {
    var kept = file.chunks.filter {
      Role($0).isNeeded
    }
    let turn = Inspection(png: file).turn
    guard turn != 1 else {
      return PNGFile(chunks: kept)
    }
    let payload = Exif.payload(
      orientation: turn
    )
    let exif = PNGFile.Chunk(
      type: "eXIf",
      data: Array(
        payload.dropFirst(Exif.prefix.count)
      )
    )
    // After the header, before the pixels.
    kept.insert(
      exif, at: min(1, kept.count)
    )
    return PNGFile(chunks: kept)
  }
}
