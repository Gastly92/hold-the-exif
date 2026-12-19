import Foundation

/// The EXIF data in a JPEG's APP1 segment:
/// every field, by the directory it's in.
struct Exif: Equatable {
  /// Where a field sits.
  enum Place: Equatable {
    /// IFD0: the main image.
    case main
    /// The EXIF directory: capture details.
    case capture
    /// The GPS directory: location.
    case gps
    /// The interoperability directory.
    case interop
    /// IFD1: the embedded thumbnail.
    case thumbnail
  }

  /// One field and where it was found.
  struct Entry: Equatable {
    let place: Place
    let field: TIFFField
  }

  /// What an EXIF APP1 payload starts with.
  static let prefix = Array("Exif".utf8)
    + [0, 0]

  /// Tags that point to other directories
  /// or to the thumbnail's bytes, not data
  /// of their own.
  private static let links: Set<UInt16> = [
    0x8769, 0x8825, 0xA005, 0x0201, 0x0202,
  ]

  /// Every field, links left out.
  let entries: [Entry]

  /// Reads an APP1 payload that starts with
  /// `prefix`; nil if it doesn't.
  init?(payload: [UInt8]) {
    guard payload.starts(with: Self.prefix),
      let tiff = TIFFReader(
        bytes: Array(payload.dropFirst(6))
      )
    else { return nil }
    var found: [Entry] = []
    var seen: Set<Int> = []
    func read(_ offset: Int, as place: Place)
      -> [TIFFField] {
      let new = seen.insert(offset).inserted
      guard new else {
        return []
      }
      let fields = tiff.directory(at: offset)
        .fields
      found += fields.map {
        Entry(place: place, field: $0)
      }
      return fields
    }
    let main = read(tiff.first, as: .main)
    for field in main {
      let target = Int(field.number ?? 0)
      if field.tag == 0x8769 {
        let capture = read(
          target, as: .capture
        )
        let interop = capture.first {
          $0.tag == 0xA005
        }
        _ = read(
          Int(interop?.number ?? 0),
          as: .interop
        )
      } else if field.tag == 0x8825 {
        _ = read(target, as: .gps)
      }
    }
    let next = tiff.directory(at: tiff.first)
      .next
    _ = read(next, as: .thumbnail)
    entries = found.filter {
      !Self.links.contains($0.field.tag)
        || $0.place == .thumbnail
    }
  }

  /// The field `tag` in `place`, if any.
  func field(
    _ tag: UInt16,
    in place: Place
  ) -> TIFFField? {
    entries.first {
      $0.place == place
        && $0.field.tag == tag
    }?.field
  }

  /// How the picture is turned for display
  /// (1 to 8; 1, upright, if not given).
  var orientation: Int {
    let value = field(0x0112, in: .main)?
      .number
    guard let value, (1...8).contains(value)
    else { return 1 }
    return Int(value)
  }

  /// The GPS position, in degrees (south
  /// and west negative), if given.
  var location: Coordinate? {
    let lat = field(2, in: .gps)?.decimals
    let lon = field(4, in: .gps)?.decimals
    guard let lat, let lon,
      lat.count == 3, lon.count == 3
    else { return nil }
    func degrees(
      _ parts: [Double],
      ref: UInt16,
      minus letter: String
    ) -> Double {
      let sign: Double =
        field(ref, in: .gps)?.text == letter
        ? -1 : 1
      return sign * (parts[0]
        + parts[1] / 60 + parts[2] / 3600)
    }
    return Coordinate(
      latitude: degrees(
        lat, ref: 1, minus: "S"
      ),
      longitude: degrees(
        lon, ref: 3, minus: "W"
      )
    )
  }

  /// A payload holding only `orientation`,
  /// to keep a turned photo upright.
  static func payload(
    orientation: Int
  ) -> [UInt8] {
    let tiff = TIFFWriter.bytes(
      TIFFDirectory(fields: [
        (
          0x0112,
          .short(UInt16(orientation))
        ),
      ])
    )
    return prefix + tiff
  }
}

/// A place on Earth, in degrees.
struct Coordinate: Equatable {
  let latitude: Double
  let longitude: Double
}
