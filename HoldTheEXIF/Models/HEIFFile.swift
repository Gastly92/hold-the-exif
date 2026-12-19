import Foundation

/// A HEIF photo (HEIC) split into its
/// items, as stored: nothing decoded or
/// re-encoded, so writing it back gives
/// the same bytes for every item kept.
struct HEIFFile: Equatable {
  /// Why bytes couldn't be read as HEIF.
  enum Failure: Error, Equatable {
    /// A box is cut short or malformed, or
    /// a part every HEIF has is missing.
    case damaged
  }

  /// A box: its four-letter type and what
  /// follows its header.
  struct Box: Equatable {
    let type: String
    let body: [UInt8]
  }

  /// A property an item uses: its place
  /// among `properties`, from 1.
  struct Use: Equatable {
    let index: Int
    /// Whether a reader must understand it
    /// to show the item.
    let essential: Bool
  }

  /// One item: a picture, a tile of one,
  /// a thumbnail or metadata.
  struct Item: Equatable {
    let id: UInt32
    /// Its four-letter type, e.g. "hvc1"
    /// or "Exif".
    let type: String
    /// Its entry's flags (1: hidden).
    let flags: UInt32
    let name: String
    /// For "mime" items, e.g.
    /// "application/rdf+xml" (XMP).
    let contentType: String?
    let data: [UInt8]
    let uses: [Use]
  }

  /// Items of one kind pointing to others,
  /// e.g. a thumbnail ("thmb") to the
  /// picture it shows.
  struct Link: Equatable {
    let type: String
    let from: UInt32
    /// The items it points to.
    let ends: [UInt32]
  }

  /// The file type box's contents.
  let brands: [UInt8]
  /// The handler box's contents.
  let handler: [UInt8]
  /// The item shown as the photo.
  let primary: UInt32
  let items: [Item]
  let links: [Link]
  /// Every item property, in order.
  let properties: [Box]
  /// Boxes the app doesn't use (anything
  /// but the file type, the metadata and
  /// the media data).
  let others: [Box]

  init(
    brands: [UInt8],
    handler: [UInt8],
    primary: UInt32,
    items: [Item],
    properties: [Box],
    links: [Link] = [],
    others: [Box] = []
  ) {
    self.brands = brands
    self.handler = handler
    self.primary = primary
    self.items = items
    self.links = links
    self.properties = properties
    self.others = others
  }

  /// Reads `bytes`, or throws `Failure`.
  init(bytes: [UInt8]) throws {
    let top = try BoxReader.boxes(
      bytes[...]
    )
    let ftyp = Self.first("ftyp", in: top)
    let meta = Self.first("meta", in: top)
    guard let ftyp, let meta
    else { throw Failure.damaged }
    let parts = try BoxReader.boxes(
      meta.body.dropFirst(4)
    )
    func part(_ type: String) -> Box? {
      Self.first(type, in: parts)
    }
    guard let hdlr = part("hdlr"),
      let pitm = part("pitm"),
      let iloc = part("iloc"),
      let iinf = part("iinf")
    else { throw Failure.damaged }
    let places = try Self.places(iloc.body)
    let idat = part("idat")?.body ?? []
    let uses = try part("iprp").map {
      try Self.uses($0.body)
    }
    let entries = try Self.entries(iinf.body)
    brands = ftyp.body
    handler = hdlr.body
    primary = try Self.primary(pitm.body)
    let data = try Self.data(
      places, file: bytes, idat: idat
    )
    items = entries.map { entry in
      Item(
        id: entry.id,
        type: entry.type,
        flags: entry.flags,
        name: entry.name,
        contentType: entry.contentType,
        data: data[entry.id] ?? [],
        uses: uses?.map[entry.id] ?? []
      )
    }
    links = try part("iref").map {
      try Self.links($0.body)
    } ?? []
    properties = uses?.properties ?? []
    others = top.filter {
      !Self.known.contains($0.type)
    } + parts.filter {
      !Self.used.contains($0.type)
    }
  }

  /// The first of `boxes` of `type`.
  private static func first(
    _ type: String,
    in boxes: [Box]
  ) -> Box? {
    boxes.first { $0.type == type }
  }

  /// Top-level boxes the app reads.
  private static let known = [
    "ftyp", "meta", "mdat",
  ]

  /// Metadata boxes the app reads.
  private static let used = [
    "hdlr", "pitm", "iloc", "iinf", "iref",
    "iprp", "idat", "dinf",
  ]

  /// The item with `id`, if any.
  func item(_ id: UInt32) -> Item? {
    items.first { $0.id == id }
  }

  /// The items `id` links to with `type`.
  func linked(
    from id: UInt32,
    _ type: String
  ) -> [UInt32] {
    links.filter {
      $0.type == type && $0.from == id
    }
    .flatMap(\.ends)
  }

  /// The items linking to `id` with
  /// `type`.
  func linking(
    to id: UInt32,
    _ type: String
  ) -> [UInt32] {
    links.filter {
      $0.type == type
        && $0.ends.contains(id)
    }
    .map(\.from)
  }

  /// The properties item `id` uses, in
  /// order.
  func properties(of id: UInt32) -> [Box] {
    (item(id)?.uses ?? []).compactMap {
      properties[safe: $0.index - 1]
    }
  }
}
