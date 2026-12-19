@testable import HoldTheEXIF

/// HEIF files built item by item, for
/// tests.
enum HEIFSamples {
  private typealias Box = HEIFFile.Box

  /// A grid of two tiles (one missing),
  /// with an alpha grid of one tile, a
  /// depth map, a thumbnail, EXIF and a
  /// description.
  static func grid(
    profile: HEIFFile.Box?
  ) -> HEIFFile {
    let more = profile == nil ? [] : [6]
    let properties = [
      Box(type: "ispe", body: [0, 0, 0, 0]),
      Box(type: "hvcC", body: [1]),
      Box(type: "udes", body: [0, 0, 0, 0]),
      auxiliary(1),
      auxiliary(2),
    ] + (profile.map { [$0] } ?? [])
    return HEIFFile(
      brands: Array("heic".utf8),
      handler: Array("pict".utf8),
      primary: 1,
      items: [
        item(1, "grid", uses: [1, 3] + more),
        item(2, "hvc1", uses: [2]),
        item(3, "hvc1", uses: [2]),
        item(4, "grid", uses: [4]),
        item(6, "hvc1", uses: [2]),
        item(7, "hvc1", uses: [2, 1]),
        item(8, "Exif", data: [0, 0, 0, 0]),
        item(9, "hvc1", uses: [2, 5]),
      ],
      properties: properties,
      links: [
        link("dimg", 1, [2, 3, 99]),
        link("auxl", 4, [1]),
        link("auxl", 9, [1]),
        link("dimg", 4, [6]),
        link("thmb", 7, [1]),
        link("cdsc", 8, [1]),
      ]
    )
  }

  /// An auxiliary picture's type: HEVC's
  /// alpha (1) or depth (2).
  static func auxiliary(
    _ number: Int
  ) -> HEIFFile.Box {
    let name = "urn:mpeg:hevc:2015:auxid:"
    return HEIFFile.Box(
      type: "auxC",
      body: [0, 0, 0, 0]
        + BoxWriter.text("\(name)\(number)")
    )
  }

  static func link(
    _ type: String,
    _ from: UInt32,
    _ ends: [UInt32]
  ) -> HEIFFile.Link {
    .init(type: type, from: from, ends: ends)
  }

  /// An item with `uses` (places from 1);
  /// its data is its ID unless given.
  static func item(
    _ id: UInt32,
    _ type: String,
    data: [UInt8]? = nil,
    uses: [Int] = []
  ) -> HEIFFile.Item {
    HEIFFile.Item(
      id: id,
      type: type,
      flags: 0,
      name: "Item \(id)",
      contentType: nil,
      data: data ?? [UInt8(id)],
      uses: uses.map {
        .init(index: $0, essential: false)
      }
    )
  }
}
