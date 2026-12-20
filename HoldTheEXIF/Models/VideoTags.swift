import Foundation

extension VideoFile {
  /// One piece of metadata: its key (a box
  /// type, e.g. "©xyz", or a key name, e.g.
  /// "com.apple.quicktime.make") and its
  /// text, if it's text.
  struct Tag: Equatable {
    let key: String
    let text: String?
  }

  /// Words in a key that say its kind, in
  /// the order they're tried (a lens model
  /// is a lens, not a camera). Any other
  /// key is other data.
  private static let words: [
    (Kind, [String])
  ] = [
    (.location, ["©xyz", "location"]),
    (.date, ["©day", "date", "made"]),
    (.lens, ["lens", "focal"]),
    (.camera, [
      "©mak", "©mod", "make", "model",
    ]),
    (.software, [
      "©swr", "©too", "©enc", "software",
      "encoder",
    ]),
    (.identity, [
      "©art", "©aut", "author", "artist",
      "identifier", "copyright", "owner",
      "serial",
    ]),
    (.comment, [
      "©nam", "©cmt", "©des", "©inf",
      "title", "comment", "description",
    ]),
    (.xmp, ["xmp"]),
  ]
  /// Boxes of metadata inside the movie,
  /// a track or its media.
  static let userData: Set<String> = [
    "udta", "meta",
  ]
  /// Seconds from QuickTime's epoch (1904)
  /// to 1970's.
  private static let epoch = 2_082_844_800

  /// The kind of data `key` holds.
  static func kind(of key: String) -> Kind {
    let name = key.lowercased()
    let found = words.first { entry in
      entry.1.contains { name.contains($0) }
    }
    return found?.0 ?? .otherData
  }

  /// Every box the clean copy leaves out:
  /// user data and metadata boxes in the
  /// movie, its tracks and their media,
  /// top-level UUID and metadata boxes
  /// (XMP, for one), and timed metadata
  /// tracks.
  var metadata: [Box] {
    let top = boxes.filter {
      ["uuid", "meta"].contains($0.type)
    }
    let media = mediaTracks.compactMap {
      $0.first("mdia")
    }
    let holders = [moov] + mediaTracks
      + media
    let inside = holders.flatMap { box in
      box.boxes.filter {
        Self.userData.contains($0.type)
      }
    }
    return top + inside + timedTracks
  }

  /// Every piece of metadata, in the order
  /// stored.
  var tags: [Tag] {
    let made = created.map {
      [Tag(key: "made", text: $0)]
    } ?? []
    return metadata.flatMap(tags) + made
  }

  /// How much of `kind` the video carries,
  /// or nil if none.
  func detail(_ kind: Kind) -> Detail? {
    if kind == .orientation {
      return turn == 1 ? nil : .turned(turn)
    }
    let mine = tags.filter {
      Self.kind(of: $0.key) == kind
    }
    guard !mine.isEmpty else {
      return nil
    }
    let texts = mine.compactMap(\.text)
      .map {
        $0.trimmingCharacters(
          in: .whitespaces
        )
      }
      .filter { !$0.isEmpty }
    let unique = texts.reduce(
      into: [String]()
    ) {
      if !$0.contains($1) { $0.append($1) }
    }
    switch kind {
    case .location:
      let place = unique.lazy
        .compactMap(Self.place)
        .first
      return place.map { .place($0) }
        ?? .count(mine.count)
    case .date, .camera, .software, .lens:
      let shown = kind == .date
        ? unique.prefix(1).map(When.shown)
        : unique
      return shown.isEmpty
        ? .count(mine.count)
        : .text(shown.joined(separator: " "))
    default:
      return .count(mine.count)
    }
  }

  /// A place written as ISO 6709 says
  /// (e.g. "+48.8567+002.3508+035.000/"),
  /// or nil if it isn't one.
  static func place(
    _ text: String
  ) -> Coordinate? {
    var numbers: [String] = []
    let head = text.prefix { $0 != "/" }
    for char in head {
      if char == "+" || char == "-" {
        numbers.append(String(char))
      } else if !numbers.isEmpty {
        numbers[numbers.count - 1]
          .append(char)
      }
    }
    let values = numbers.compactMap(
      Double.init
    )
    guard values.count >= 2,
      abs(values[0]) <= 90,
      abs(values[1]) <= 180
    else { return nil }
    return Coordinate(
      latitude: values[0],
      longitude: values[1]
    )
  }

  /// When the movie, or else a track, was
  /// made or changed, from its header:
  /// none if every header's times are 0.
  private var created: String? {
    let seconds = times.flatMap { range in
      var read = BoxReader(
        Array(bytes(range))
      )
      let size = range.count / 2
      return [
        try? read.number(size),
        try? read.number(size),
      ]
    }
    let first = seconds.compactMap(\.self)
      .first { $0 != 0 }
    return first.map {
      Date(
        timeIntervalSince1970: Double(
          $0 - Self.epoch
        )
      )
      .formatted(.iso8601)
    }
  }

  /// The pieces of metadata in `box`.
  private func tags(in box: Box) -> [Tag] {
    switch box.type {
    case "udta":
      return box.boxes.flatMap { item in
        item.type == "meta"
          ? tags(in: item)
          : [
            Tag(
              key: item.type,
              text: said(item)
            ),
          ]
      }
    case "meta":
      return listed(box)
    case "trak":
      return [Tag(key: "track", text: nil)]
    default:
      return [Tag(key: box.type, text: nil)]
    }
  }

  /// A metadata box's items: named by its
  /// keys box (Apple's) or by their own
  /// types (iTunes'); the box itself if it
  /// has no list.
  private func listed(_ box: Box) -> [Tag] {
    guard let list = box.first("ilst") else {
      return [Tag(key: "meta", text: nil)]
    }
    let names = box.first("keys")
      .map(keys) ?? []
    return list.boxes.map { item in
      var read = BoxReader(
        BoxWriter.code(item.type)
      )
      let index = (try? read.number(4)) ?? 0
      let key = names.isEmpty
        ? item.type
        : names[safe: index - 1] ?? item.type
      let value = item.first("data")
        .flatMap(text)
      return Tag(key: key, text: value)
    }
  }

  /// The names a keys box lists, in order.
  private func keys(
    _ box: Box
  ) -> [String] {
    let body = Array(bytes(box.body))
    var read = BoxReader(body)
    let count = (try? read.full())
      .flatMap { _ in try? read.number(4) }
      ?? 0
    var names: [String] = []
    for _ in 0..<min(count, 10_000) {
      guard let size = try? read.number(4),
        size >= 8,
        (try? read.take(4)) != nil,
        let name = try? read.take(size - 8)
      else { break }
      names.append(
        String(bytes: name, encoding: .utf8)
          ?? ""
      )
    }
    return names
  }

  /// A data box's value, if it's UTF-8
  /// text (type 1).
  private func text(_ box: Box) -> String? {
    let body = Array(bytes(box.body))
    guard body.count >= 8,
      body[1...3] == [0, 0, 1]
    else { return nil }
    return String(
      bytes: body.dropFirst(8),
      encoding: .utf8
    )
  }

  /// A QuickTime user data item's text: a
  /// 2-byte length, a 2-byte language,
  /// then the text.
  private func said(
    _ box: Box
  ) -> String? {
    let body = Array(bytes(box.body))
    var read = BoxReader(body)
    guard let length = try? read.number(2),
      (try? read.take(2)) != nil,
      let text = try? read.take(length)
    else { return nil }
    return String(
      bytes: text,
      encoding: .utf8
    )
  }
}

extension VideoFile {
  /// Its boxes for the technical view: the
  /// top-level ones, with the movie box's
  /// own in its place.
  var parts: [Inspection.Part] {
    boxes.flatMap {
      $0.type == "moov" ? moov.boxes : [$0]
    }
    .map {
      Inspection.Part(
        name: $0.type,
        role: role($0),
        size: $0.size
      )
    }
  }

  /// What `box` holds.
  private func role(_ box: Box) -> Role {
    if box.type == "mdat" {
      return .media
    }
    if timedTracks.contains(box) {
      return .timed
    }
    return metadata.contains(box)
      ? .otherApp : .structure
  }
}
