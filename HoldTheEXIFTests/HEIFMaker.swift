@testable import HoldTheEXIF

/// Builds HEIF files box by box, for cases
/// `HEIFFile.bytes` never writes.
enum HEIFMaker {
  /// A file type box.
  static let ftyp = BoxWriter.box(
    "ftyp", Array("heic\0\0\0\0mif1".utf8)
  )

  /// A handler box for pictures.
  static let hdlr = BoxWriter.full(
    "hdlr",
    [0, 0, 0, 0] + Array("pict".utf8)
      + [UInt8](repeating: 0, count: 13)
  )

  /// A primary item box naming item 1.
  static let pitm = BoxWriter.full(
    "pitm", [0, 1]
  )

  /// One item entry: `id`, `type`, `name`.
  static func infe(
    _ id: Int,
    _ type: String = "hvc1",
    version: Int = 2
  ) -> [UInt8] {
    let wide = BoxWriter.number(
      id, version > 2 ? 4 : 2
    )
    return BoxWriter.full(
      "infe",
      version: version,
      flags: 0,
      wide + [0, 0] + Array(type.utf8)
        + BoxWriter.text("")
    )
  }

  /// An item information box holding
  /// `entries`.
  static func iinf(
    _ entries: [UInt8]...
  ) -> [UInt8] {
    BoxWriter.full(
      "iinf",
      [0, UInt8(entries.count)]
        + entries.flatMap(\.self)
    )
  }

  /// An item location box, version 0,
  /// 4-byte offsets and lengths: each
  /// item's ID, offset and length.
  static func iloc(
    _ places: [Int]...
  ) -> [UInt8] {
    let all = places.flatMap { place in
      let id = BoxWriter.number(place[0], 2)
      let offset = BoxWriter.number(
        place[1], 4
      )
      let length = BoxWriter.number(
        place[2], 4
      )
      let head: [UInt8] = [0, 0, 0, 1]
      return id + head + offset + length
    }
    let count = BoxWriter.number(
      places.count, 2
    )
    let sizes: [UInt8] = [0x44, 0x00]
    return BoxWriter.full(
      "iloc", sizes + count + all
    )
  }

  /// A file: the file type, then a
  /// metadata box of `parts`, then `rest`.
  static func file(
    _ parts: [UInt8]...,
    rest: [UInt8] = []
  ) -> [UInt8] {
    ftyp + BoxWriter.full(
      "meta", parts.flatMap(\.self)
    ) + rest
  }

  /// A file with a handler, primary item
  /// 1, and `parts`.
  static func picture(
    _ parts: [UInt8]...
  ) -> [UInt8] {
    let all = [hdlr, pitm] + parts
    return ftyp + BoxWriter.full(
      "meta", all.flatMap(\.self)
    )
  }
}
