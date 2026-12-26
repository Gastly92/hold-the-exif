import Foundation

/// Made-up photos for the screens UI and
/// snapshot tests open, built from a tiny
/// synthetic JPEG: no real person's photo
/// or data.
enum SamplePhoto {
  /// A 48 × 32 picture (sky, grass and a
  /// red square), with only a JFIF header.
  static let plain: [UInt8] = {
    let text = base64.joined()
    let data = Data(base64Encoded: text)
    return data.map { [UInt8]($0) } ?? []
  }()

  /// `plain` cut short: a damaged JPEG.
  static var damaged: [UInt8] {
    Array(plain.prefix(200))
  }

  /// The start of a GIF file.
  static let gif = Array("GIF89a".utf8)

  /// `plain` with every kind of metadata
  /// the app reports: EXIF (location,
  /// dates, camera, lens, names, software,
  /// a thumbnail, other fields, turned
  /// 90°),
  /// XMP, IPTC, a comment and a second
  /// picture after its end.
  static var tagged: [UInt8] {
    tagged(plain)
  }

  /// `picture`, a JPEG, with the same
  /// metadata as `tagged`: App Store
  /// screenshots show a bigger picture.
  static func tagged(
    _ picture: [UInt8]
  ) -> [UInt8] {
    adding(
      [
        .init(marker: 0xE1, payload: exif),
        .init(marker: 0xE1, payload: xmp),
        .init(marker: 0xED, payload: iptc),
        .init(
          marker: 0xFE,
          payload: Array("Sample photo".utf8)
        ),
      ],
      to: picture,
      trailer: plain
    )
  }

  /// `plain` turned 90°, with one more EXIF
  /// field (raw bytes) and a few bytes after
  /// its end: few enough rows to fit on one
  /// screen.
  static var turned: [UInt8] {
    let version = TIFFDirectory(fields: [
      (0x9000, .bytes(Array("0232".utf8))),
    ])
    let main = TIFFDirectory(fields: [
      (0x0112, .short(6)),
      (0x8769, .directory(version)),
    ])
    let payload = Exif.prefix
      + TIFFWriter.bytes(main)
    let segment = JPEGFile.Segment(
      marker: 0xE1, payload: payload
    )
    return adding(
      [segment],
      to: plain,
      trailer: [1, 2, 3, 4]
    )
  }

  /// `picture` with `extra` segments after
  /// its JFIF header and `trailer` after
  /// its end.
  private static func adding(
    _ extra: [JPEGFile.Segment],
    to picture: [UInt8],
    trailer: [UInt8]
  ) -> [UInt8] {
    let empty = JPEGFile(segments: [])
    let read = try? JPEGFile(bytes: picture)
    let parts = (read ?? empty).segments
    let all = Array(parts.prefix(1)) + extra
      + Array(parts.dropFirst())
    return JPEGFile(
      segments: all,
      trailer: trailer
    )
    .bytes
  }

  private static let base64 = [
    "/9j/4AAQSkZJRgABAQAAAAAAAAD/2wBDAAoH",
    "BwgHBgoICAgLCgoLDhgQDg0NDh0VFhEYIx8l",
    "JCIfIiEmKzcvJik0KSEiMEExNDk7Pj4+JS5E",
    "SUM8SDc9Pjv/2wBDAQoLCw4NDhwQEBw7KCIo",
    "Ozs7Ozs7Ozs7Ozs7Ozs7Ozs7Ozs7Ozs7Ozs7",
    "Ozs7Ozs7Ozs7Ozs7Ozs7Ozs7Ozs7Ozv/wAAR",
    "CAAgADADASIAAhEBAxEB/8QAGAABAQEBAQAA",
    "AAAAAAAAAAAAAAQGAwX/xAAmEAABAAkEAgMA",
    "AAAAAAAAAAAAAQIDBAUREhMVQVSj0SFRMWFx",
    "/8QAGAEBAAMBAAAAAAAAAAAAAAAAAAMEBQb/",
    "xAAgEQAABQQDAQAAAAAAAAAAAAAAAQIREwQU",
    "IUEDUXES/9oADAMBAAIRAxEAPwD0Hxuh0omz",
    "qqnrL4OTu+oeG6rK1TVPzVPT8KYq4t3i1YZ1",
    "Uzn5Qj17J3CGPbF9ZtGrGlRE5pqQnRP2OSsq",
    "bhkmfy5a8fIscFFQnQmpbSMe8vlsP5oW2haL",
    "LQtGlcjBgEdoWiy0LQuQgHDPwjd8a3Qz8I3f",
    "Gt0YkHPyKE86uiG2z8I3fGt0M/CN3xrdGJAk",
    "UE6uiG2z8I3fGt0M/CN3xrdGJAkUE6uiH//Z",
  ]

  /// EXIF: IFD0, its capture, GPS and
  /// thumbnail directories.
  static var exif: [UInt8] {
    let capture = TIFFDirectory(fields: [
      (0x9000, .bytes(Array("0232".utf8))),
      (0x9003, .text("2026:01:15 09:41:00")),
      (0x9004, .text("2026:01:15 09:41:00")),
      (0xA433, .text("Northwind")),
      (0xA434, .text("24-70mm f/2.8")),
      (0xA431, .text("NW7-000042")),
      (0x829A, .fractions([1, 250])),
      (0x829D, .fractions([28, 10])),
      (0x8827, .short(100)),
    ])
    let gps = TIFFDirectory(fields: [
      (1, .text("N")),
      (2, .fractions([48, 1, 51, 1, 24, 1])),
      (3, .text("E")),
      (4, .fractions([2, 1, 21, 1, 3, 1])),
    ])
    let thumbnail = TIFFDirectory(fields: [
      (0x0103, .short(6)),
      (0x0201, .blob(plain)),
      (0x0202, .long(UInt32(plain.count))),
    ])
    let main = TIFFDirectory(
      fields: [
        (0x010F, .text("Northwind")),
        (0x0110, .text("NW-7")),
        (0x0112, .short(6)),
        (0x0131, .text("Sample Editor 2.1")),
        (
          0x0132,
          .text("2026:01:16 18:05:12")
        ),
        (0x013B, .text("Alex Example")),
        (0x8769, .directory(capture)),
        (0x8825, .directory(gps)),
      ],
      next: [thumbnail]
    )
    return Exif.prefix
      + TIFFWriter.bytes(main)
  }

  /// XMP naming a creator, as a JPEG holds
  /// it.
  private static var xmp: [UInt8] {
    Array(
      "http://ns.adobe.com/xap/1.0/".utf8
    ) + [0] + xmpPacket
  }

  /// XMP naming a creator.
  static var xmpPacket: [UInt8] {
    let packet = """
      <x:xmpmeta xmlns:x="adobe:ns:meta/">\
      <rdf:RDF xmlns:rdf="http://www.w3.org/\
      1999/02/22-rdf-syntax-ns#">\
      <rdf:Description xmlns:dc="http://purl\
      .org/dc/elements/1.1/" dc:creator=\
      "Alex Example"/></rdf:RDF></x:xmpmeta>
      """
    return Array(packet.utf8)
  }

  /// IPTC in a Photoshop resource: a byline.
  private static var iptc: [UInt8] {
    let name = Array("Alex Example".utf8)
    let record: [UInt8] = [
      0x1C, 2, 80, 0, UInt8(name.count),
    ] + name
    let size = UInt8(record.count)
    let even = record.count.isMultiple(of: 2)
    let pad: [UInt8] = even ? [] : [0]
    let head = Array("Photoshop 3.0".utf8)
      + [0] + Array("8BIM".utf8)
    let resource: [UInt8] = [4, 4, 0, 0]
      + [0, 0, 0, size]
    return head + resource + record + pad
  }
}
