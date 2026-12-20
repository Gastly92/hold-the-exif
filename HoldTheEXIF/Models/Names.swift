import Foundation

extension Kind {
  /// What the app calls this kind of data.
  var title: String {
    switch self {
    case .location:
      String(localized: "Location")
    case .date:
      String(
        localized: "Date and time taken"
      )
    case .camera:
      String(localized: "Camera")
    case .lens:
      String(localized: "Lens")
    case .identity:
      String(
        localized: "Names and serial numbers"
      )
    case .software:
      String(localized: "Editing software")
    case .thumbnail:
      String(localized: "Embedded thumbnail")
    case .otherExif:
      String(
        localized: "Other camera settings"
      )
    case .xmp:
      String(localized: "XMP metadata")
    case .iptc:
      String(localized: "IPTC metadata")
    case .comment:
      String(localized: "Comments")
    case .otherData:
      String(localized: "Other app data")
    case .trailer:
      String(
        localized: "Data after the image"
      )
    case .orientation:
      String(localized: "Orientation")
    case .colorProfile:
      String(localized: "Color profile")
    }
  }

  /// SF Symbols, by kind.
  private static let icons: [
    Self: String
  ] = [
    .location: "location",
    .date: "calendar",
    .camera: "camera",
    .lens: "camera.aperture",
    .identity: "person.text.rectangle",
    .software: "wand.and.stars",
    .thumbnail: "photo",
    .otherExif: "slider.horizontal.3",
    .xmp: "doc.text",
    .iptc: "doc.text",
    .comment: "text.bubble",
    .otherData: "shippingbox",
    .trailer: "square.stack",
    .orientation: "rotate.right",
    .colorProfile: "paintpalette",
  ]

  /// An SF Symbol for this kind.
  var icon: String {
    Self.icons[self] ?? "doc"
  }

  /// Why a kept kind stays in the copy.
  var reason: String? {
    switch self {
    case .orientation:
      String(localized: """
        Kept so the picture stays the \
        right way up. Nothing else is kept \
        with it.
        """)
    case .colorProfile:
      String(localized: """
        Kept so colors look the same. A \
        color profile can hold text, such \
        as who made it.
        """)
    default:
      nil
    }
  }

  /// Whether the detail counts fields (so
  /// it's shown as "3 fields").
  var countsFields: Bool {
    [
      .location, .date, .camera, .lens,
      .identity, .software, .otherExif,
    ].contains(self)
  }
}

extension Detail {
  /// How a turned photo is shown, e.g.
  /// "Turned 90° clockwise".
  static func turn(_ value: Int) -> String {
    switch value {
    case 2:
      String(localized: "Mirrored")
    case 3:
      String(localized: "Turned upside down")
    case 4:
      String(
        localized: "Mirrored upside down"
      )
    case 5:
      String(localized: """
        Mirrored and turned 90° \
        counterclockwise
        """)
    case 6:
      String(
        localized: "Turned 90° clockwise"
      )
    case 7:
      String(localized: """
        Mirrored and turned 90° clockwise
        """)
    default:
      String(localized: """
        Turned 90° counterclockwise
        """)
    }
  }
}

extension Report.Outcome {
  /// What went wrong, for kinds that
  /// didn't come out as meant.
  var note: String? {
    switch self {
    case .remaining:
      String(localized: "Still in the copy")
    case .lost:
      String(localized: """
        Changed or missing in the copy
        """)
    default:
      nil
    }
  }
}

extension Role {
  /// What a segment, item or box holds,
  /// for the technical view.
  var title: String {
    switch self {
    case .jfif:
      String(localized: "JFIF header")
    case .exif:
      String(localized: "EXIF metadata")
    case .xmp:
      String(localized: "XMP metadata")
    case .colorProfile:
      String(localized: "Color profile")
    case .iptc:
      String(localized: "IPTC metadata")
    case .adobe:
      String(localized: "Adobe color data")
    case .comment:
      String(localized: "Comment")
    case .jfifThumbnail:
      String(localized: "JFIF thumbnail")
    case .otherApp:
      String(localized: "Other app data")
    case .image:
      String(localized: "Picture")
    case .thumbnail:
      String(localized: "Thumbnail")
    case .media:
      String(localized: "Video and sound")
    case .timed:
      String(localized: "Timed metadata")
    case .structure:
      String(localized: "File structure")
    }
  }
}

extension JPEGFile.Segment {
  /// The marker's standard short name,
  /// e.g. "APP1" or "SOS".
  static func name(
    _ marker: UInt8
  ) -> String {
    let names: [UInt8: String] = [
      0xC4: "DHT", 0xCC: "DAC", 0xDA: "SOS",
      0xDB: "DQT", 0xDD: "DRI", 0xFE: "COM",
    ]
    if let name = names[marker] {
      return name
    }
    // The low four bits number them.
    let index = marker & 0x0F
    switch marker {
    case 0xC0...0xCF:
      return "SOF\(index)"
    case 0xD0...0xD7:
      return "RST\(index)"
    case 0xE0...0xEF:
      return "APP\(index)"
    default:
      return String(
        format: "0x%02X", Int(marker)
      )
    }
  }
}

extension Exif {
  /// Standard EXIF tag names, by tag.
  private static let names: [
    UInt16: String
  ] = [
    0x0103: "Compression",
    0x010F: "Make",
    0x0110: "Model",
    0x0112: "Orientation",
    0x011A: "XResolution",
    0x011B: "YResolution",
    0x0128: "ResolutionUnit",
    0x0131: "Software",
    0x0132: "DateTime",
    0x013B: "Artist",
    0x0201: "JPEGInterchangeFormat",
    0x0202: "JPEGInterchangeFormatLength",
    0x0213: "YCbCrPositioning",
    0x8298: "Copyright",
    0x829A: "ExposureTime",
    0x829D: "FNumber",
    0x8822: "ExposureProgram",
    0x8827: "ISOSpeedRatings",
    0x9000: "ExifVersion",
    0x9003: "DateTimeOriginal",
    0x9004: "DateTimeDigitized",
    0x9010: "OffsetTime",
    0x9011: "OffsetTimeOriginal",
    0x9012: "OffsetTimeDigitized",
    0x920A: "FocalLength",
    0x927C: "MakerNote",
    0x9286: "UserComment",
    0xA001: "ColorSpace",
    0xA002: "PixelXDimension",
    0xA003: "PixelYDimension",
    0xA420: "ImageUniqueID",
    0xA430: "CameraOwnerName",
    0xA431: "BodySerialNumber",
    0xA433: "LensMake",
    0xA434: "LensModel",
    0xA435: "LensSerialNumber",
  ]

  /// GPS tag names, by tag.
  private static let gpsNames: [
    UInt16: String
  ] = [
    0: "GPSVersionID",
    1: "GPSLatitudeRef",
    2: "GPSLatitude",
    3: "GPSLongitudeRef",
    4: "GPSLongitude",
    5: "GPSAltitudeRef",
    6: "GPSAltitude",
    7: "GPSTimeStamp",
    29: "GPSDateStamp",
  ]

  /// The standard name of `entry`'s tag, or
  /// its number, e.g. "0x9999".
  static func name(
    of entry: Entry
  ) -> String {
    let tag = entry.field.tag
    let known = entry.place == .gps
      ? gpsNames[tag] : names[tag]
    return known ?? String(
      format: "0x%04X", Int(tag)
    )
  }
}
