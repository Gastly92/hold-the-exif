import Foundation

extension HEIFFile {
  /// The file as bytes: the file type, the
  /// metadata (handler, primary item,
  /// locations, entries, links and
  /// properties), then every item's bytes
  /// in one media data box, in order.
  var bytes: [UInt8] {
    let ftyp = BoxWriter.box("ftyp", brands)
    // Offsets are 4 bytes whatever their
    // value, so the size is known first.
    let size = meta(start: 0).count
    let start = ftyp.count + size + 8
    let data = items.flatMap(\.data)
    return ftyp + meta(start: start)
      + BoxWriter.box("mdat", data)
  }

  /// Whether item IDs need 4 bytes.
  private var wide: Bool {
    items.contains { $0.id > 0xFFFF }
      || primary > 0xFFFF
  }

  /// The metadata box, with item data
  /// starting at `start` in the file.
  private func meta(start: Int) -> [UInt8] {
    let pitm = BoxWriter.full(
      "pitm",
      version: wide ? 1 : 0,
      flags: 0,
      id(primary)
    )
    let iref = links.isEmpty
      ? []
      : BoxWriter.full(
        "iref",
        version: wide ? 1 : 0,
        flags: 0,
        links.flatMap(link)
      )
    // Its data is in this file.
    let url = BoxWriter.full(
      "url ", version: 0, flags: 1, []
    )
    let dinf = BoxWriter.box(
      "dinf",
      BoxWriter.full(
        "dref",
        BoxWriter.number(1, 4) + url
      )
    )
    return BoxWriter.full(
      "meta",
      BoxWriter.box("hdlr", handler) + dinf
        + pitm + iloc(start: start) + iinf
        + iref + iprp
    )
  }

  /// An item ID, 2 or 4 bytes.
  private func id(_ id: UInt32) -> [UInt8] {
    BoxWriter.number(Int(id), wide ? 4 : 2)
  }

  /// The item location box: one extent per
  /// item with bytes, in the media data.
  private func iloc(start: Int) -> [UInt8] {
    var offset = start
    let places = items.flatMap { item in
      // Built from the media data (method
      // 0) with no data reference.
      let method: [UInt8] = wide
        ? [0, 0] : []
      var place = id(item.id) + method
      place += [0, 0]
      let size = item.data.count
      guard size > 0 else {
        return place + [0, 0]
      }
      place += [0, 1]
      place += BoxWriter.number(offset, 4)
      place += BoxWriter.number(size, 4)
      offset += size
      return place
    }
    // 4-byte offsets and lengths, no base.
    let sizes: [UInt8] = [0x44, 0x00]
    let count = BoxWriter.number(
      items.count, wide ? 4 : 2
    )
    return BoxWriter.full(
      "iloc",
      version: wide ? 2 : 0,
      flags: 0,
      sizes + count + places
    )
  }

  /// The item information box.
  private var iinf: [UInt8] {
    let entries = items.flatMap { item in
      let type = BoxWriter.code(item.type)
      let mime = item.type == "mime"
        ? BoxWriter.text(
          item.contentType ?? ""
        )
        : []
      let big = item.id > 0xFFFF
      let id = BoxWriter.number(
        Int(item.id), big ? 4 : 2
      )
      return BoxWriter.full(
        "infe",
        version: big ? 3 : 2,
        flags: item.flags,
        id + [0, 0] + type
          + BoxWriter.text(item.name) + mime
      )
    }
    let many = items.count > 0xFFFF
    let count = BoxWriter.number(
      items.count, many ? 4 : 2
    )
    return BoxWriter.full(
      "iinf",
      version: many ? 1 : 0,
      flags: 0,
      count + entries
    )
  }

  /// One link, as a reference box.
  private func link(
    _ link: Link
  ) -> [UInt8] {
    BoxWriter.box(
      link.type,
      id(link.from)
        + BoxWriter.number(
          link.ends.count, 2
        )
        + link.ends.flatMap(id)
    )
  }

  /// The item properties box: every
  /// property, then which each item uses.
  private var iprp: [UInt8] {
    let ipco = BoxWriter.box(
      "ipco",
      properties.flatMap {
        BoxWriter.box($0.type, $0.body)
      }
    )
    let using = items.filter {
      !$0.uses.isEmpty
    }
    let big = properties.count > 0x7F
    let entries = using.flatMap { item in
      id(item.id)
        + BoxWriter.number(
          item.uses.count, 1
        )
        + item.uses.flatMap { use in
          let top = big ? 0x8000 : 0x80
          let raw = use.index
            | (use.essential ? top : 0)
          return BoxWriter.number(
            raw, big ? 2 : 1
          )
        }
    }
    let ipma = BoxWriter.full(
      "ipma",
      version: wide ? 1 : 0,
      flags: big ? 1 : 0,
      BoxWriter.number(using.count, 4)
        + entries
    )
    return BoxWriter.box("iprp", ipco + ipma)
  }
}
