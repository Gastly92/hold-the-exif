import Foundation

/// Made-up HEIC photos, like `SamplePhoto`'s
/// JPEGs: no real person's photo or data.
extension SamplePhoto {
  /// A 48 × 32 HEIC of the same picture,
  /// as libheif writes it: one HEVC item,
  /// no metadata.
  static let plainHEIC: [UInt8] = {
    let text = heicBase64.joined()
    let data = Data(base64Encoded: text)
    return data.map { [UInt8]($0) } ?? []
  }()

  /// `plainHEIC` with an EXIF item (the
  /// JPEG sample's), XMP, a thumbnail, a
  /// description and turned 90°
  /// clockwise.
  static var taggedHEIC: [UInt8] {
    heic(exif: true)
  }

  /// `taggedHEIC` without EXIF: few
  /// enough parts to fit on one screen.
  static var turnedHEIC: [UInt8] {
    heic(exif: false)
  }

  /// `plainHEIC` tagged, with or without
  /// EXIF.
  private static func heic(
    exif: Bool
  ) -> [UInt8] {
    let read = try? HEIFFile(
      bytes: plainHEIC
    )
    let main = read.flatMap {
      $0.item($0.primary)
    }
    return read.flatMap { file in
      main.map {
        tagged(file, main: $0, exif: exif)
      }
    } ?? []
  }

  /// `read` with `main` tagged.
  private static func tagged(
    _ read: HEIFFile,
    main: HEIFFile.Item,
    exif: Bool
  ) -> [UInt8] {
    let turn = HEIFFile.Box(
      type: "irot", body: [3]
    )
    let properties = read.properties + [
      turn, note,
    ]
    let count = read.properties.count
    let uses = main.uses + [
      HEIFFile.Use(
        index: count + 1, essential: true
      ),
      HEIFFile.Use(
        index: count + 2, essential: false
      ),
    ]
    let first = main.id + 1
    let notes = metadata(first + 1).filter {
      exif || $0.type != "Exif"
    }
    let items = [
      item(main, uses: uses),
      item(main, id: first),
    ] + notes
    let links = ([("thmb", first)]
      + notes.map { ("cdsc", $0.id) })
    .map {
      HEIFFile.Link(
        type: $0.0,
        from: $0.1,
        ends: [main.id]
      )
    }
    return HEIFFile(
      brands: read.brands,
      handler: read.handler,
      primary: main.id,
      items: items,
      properties: properties,
      links: links
    )
    .bytes
  }

  /// EXIF and XMP items, from `id`.
  private static func metadata(
    _ id: UInt32
  ) -> [HEIFFile.Item] {
    [
      HEIFFile.Item(
        id: id,
        type: "Exif",
        flags: 0,
        name: "",
        contentType: nil,
        // The offset to the TIFF header.
        data: [0, 0, 0, 6] + exif,
        uses: []
      ),
      HEIFFile.Item(
        id: id + 1,
        type: "mime",
        flags: 0,
        name: "XMP",
        contentType: "application/rdf+xml",
        data: xmpPacket,
        uses: []
      ),
    ]
  }

  /// A description property: language,
  /// name, description and tags.
  private static var note: HEIFFile.Box {
    let text = "en-US\0Sample\0"
      + "Sample photo\0\0"
    return HEIFFile.Box(
      type: "udes",
      body: [0, 0, 0, 0] + Array(text.utf8)
    )
  }

  /// `main` again: with other properties,
  /// or as a thumbnail with `id`.
  private static func item(
    _ main: HEIFFile.Item,
    id: UInt32? = nil,
    uses: [HEIFFile.Use]? = nil
  ) -> HEIFFile.Item {
    HEIFFile.Item(
      id: id ?? main.id,
      type: main.type,
      flags: main.flags,
      name: main.name,
      contentType: nil,
      data: main.data,
      uses: uses ?? main.uses
    )
  }

  private static let heicBase64 = [
    "AAAAHGZ0eXBoZWljAAAAAG1pZjFoZWljbWlh",
    "ZgAAAX1tZXRhAAAAAAAAACFoZGxyAAAAAAAA",
    "AABwaWN0AAAAAAAAAAAAAAAAAAAAAA5waXRt",
    "AAAAAAABAAAAImlsb2MAAAAAREAAAQABAAAA",
    "AAGhAAEAAAAAAAAApAAAACNpaW5mAAAAAAAB",
    "AAAAFWluZmUCAAAAAAEAAGh2YzEAAAAA/Wlw",
    "cnAAAADdaXBjbwAAAHZodmNDAQNwAAAAAAAA",
    "AAAAHvAA/P34+AAADwMgAAEAGEABDAH//wNw",
    "AAADAJAAAAMAAAMAHroCQCEAAQAqQgEBA3AA",
    "AAMAkAAAAwAAAwAeoCCBBZbq5Ka5uAhoMCAA",
    "AAMAIAAAAwAhIgABAAZEAcFzwIkAAAAUaXNw",
    "ZQAAAAAAAABAAAAAQAAAAChjbGFwAAAAMAAA",
    "AAEAAAAgAAAAAf////AAAAAC////4AAAAAIA",
    "AAATY29scm5jbHgAAQANAAaAAAAAEHBpeGkA",
    "AAAAAwgICAAAABhpcG1hAAAAAAAAAAEAAQWB",
    "AoMEBQAAAKxtZGF0AAAAoCgBrxOA5ktG4W3i",
    "9CbHKblkRf1hv8+VHsrZUvy12Xzknwtakh48",
    "6Kev9ggIItyPwyI0eevsZr5v5mRoZd0qm5G+",
    "S+9Ycndei+I3lWFWc0zTgEDElG5ajUVaI70q",
    "b5dSC8WTT+tToiZKCzArF/CPj21bFacd7IPf",
    "QMiHfWEr3v/Iye0RQve7s/ev3N2MIcn/zlFI",
    "DiaH0HFi8J4wCu/qaX4=",
  ]
}
