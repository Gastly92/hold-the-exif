import Foundation

/// Reading each box of a HEIF file's
/// metadata.
extension HEIFFile {
  /// Where an item's bytes are: in the file
  /// or in the item data box.
  struct Extent {
    let inIdat: Bool
    let offset: Int
    let length: Int

    /// The bytes; a length of 0 runs to the
    /// end.
    func read(
      file: [UInt8],
      idat: [UInt8]
    ) throws -> [UInt8] {
      let source = inIdat ? idat : file
      let (sum, over) = offset
        .addingReportingOverflow(length)
      let end = length == 0
        ? source.count : sum
      guard !over, offset <= end,
        end <= source.count
      else { throw Failure.damaged }
      return Array(source[offset..<end])
    }
  }

  /// One item's entry in the item list.
  struct Entry {
    let id: UInt32
    let type: String
    let flags: UInt32
    let name: String
    let contentType: String?
  }

  /// The item property boxes, and which
  /// each item uses.
  struct Uses {
    let properties: [Box]
    let map: [UInt32: [Use]]
  }

  /// Each item's bytes, by ID, from its
  /// extents.
  static func data(
    _ places: [UInt32: [Extent]],
    file: [UInt8],
    idat: [UInt8]
  ) throws -> [UInt32: [UInt8]] {
    // Items don't share bytes in the files
    // cameras write, so all fit in it.
    var left = file.count
    return try places.mapValues { extents in
      try extents.flatMap {
        let part = try $0.read(
          file: file, idat: idat
        )
        left -= part.count
        guard left >= 0 else {
          throw Failure.damaged
        }
        return part
      }
    }
  }

  /// Most extents read: a 48 MP photo has
  /// about a hundred.
  private static let maxExtents = 10_000

  static func primary(
    _ body: [UInt8]
  ) throws -> UInt32 {
    var read = BoxReader(body)
    let version = try read.full().version
    return try read.id(wide: version > 0)
  }

  /// The item location box: each item's
  /// extents.
  static func places(
    _ body: [UInt8]
  ) throws -> [UInt32: [Extent]] {
    var read = BoxReader(body)
    let version = try read.full().version
    let sizes = try read.number(1)
    let more = try read.number(1)
    let offsetSize = sizes >> 4
    let lengthSize = sizes & 0x0F
    let baseSize = more >> 4
    let indexSize = version > 0
      ? more & 0x0F : 0
    let count = try read.number(
      version < 2 ? 2 : 4
    )
    var found: [UInt32: [Extent]] = [:]
    var total = 0
    for _ in 0..<count {
      let id = try read.id(wide: version > 1)
      let method = version > 0
        ? try read.number(2) & 0x0F : 0
      _ = try read.number(2)
      let base = try read.number(baseSize)
      let extents = try read.number(2)
      total += extents
      guard method < 2,
        total <= maxExtents
      else { throw Failure.damaged }
      let list = 0..<extents
      found[id] = try list.map { _ in
        _ = try read.number(indexSize)
        let offset = try read.number(
          offsetSize
        )
        let start = base
          .addingReportingOverflow(offset)
        guard !start.overflow else {
          throw Failure.damaged
        }
        return Extent(
          inIdat: method == 1,
          offset: start.partialValue,
          length: try read.number(lengthSize)
        )
      }
    }
    return found
  }

  /// The item information box: each
  /// item's entry.
  static func entries(
    _ body: [UInt8]
  ) throws -> [Entry] {
    var read = BoxReader(body)
    let version = try read.full().version
    _ = try read.number(version == 0 ? 2 : 4)
    let boxes = try BoxReader.boxes(
      read.rest
    )
    return try boxes.filter {
      $0.type == "infe"
    }
    .map { box in
      var infe = BoxReader(box.body)
      let head = try infe.full()
      guard head.version >= 2 else {
        throw Failure.damaged
      }
      let id = try infe.id(
        wide: head.version > 2
      )
      _ = try infe.number(2)
      let type = try infe.type()
      let name = infe.text()
      return Entry(
        id: id,
        type: type,
        flags: head.flags,
        name: name,
        contentType: type == "mime"
          ? infe.text() : nil
      )
    }
  }

  /// The item reference box's links.
  static func links(
    _ body: [UInt8]
  ) throws -> [Link] {
    var read = BoxReader(body)
    let wide = try read.full().version > 0
    return try BoxReader.boxes(read.rest)
      .map { box in
        var link = BoxReader(box.body)
        let from = try link.id(wide: wide)
        let count = try link.number(2)
        return Link(
          type: box.type,
          from: from,
          ends: try (0..<count).map { _ in
            try link.id(wide: wide)
          }
        )
      }
  }

  /// The item properties box: the
  /// properties, and which each item uses.
  static func uses(
    _ body: [UInt8]
  ) throws -> Uses {
    let boxes = try BoxReader.boxes(
      body[...]
    )
    let ipco = boxes.first {
      $0.type == "ipco"
    }
    let properties = try ipco.map {
      try BoxReader.boxes($0.body[...])
    } ?? []
    var map: [UInt32: [Use]] = [:]
    let maps = boxes.filter {
      $0.type == "ipma"
    }
    for ipma in maps {
      var read = BoxReader(ipma.body)
      let head = try read.full()
      let big = head.flags & 1 == 1
      let count = try read.number(4)
      for _ in 0..<count {
        let id = try read.id(
          wide: head.version > 0
        )
        let uses = try read.number(1)
        let all = try (0..<uses)
          .map { _ in
            let raw = try read.number(
              big ? 2 : 1
            )
            let top = big ? 0x8000 : 0x80
            return Use(
              index: raw & (top - 1),
              essential: raw & top != 0
            )
          }
        map[id, default: []] += all
      }
    }
    return Uses(
      properties: properties,
      map: map
    )
  }
}
