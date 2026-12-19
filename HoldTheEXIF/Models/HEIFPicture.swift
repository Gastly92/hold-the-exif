import Foundation

extension HEIFFile {
  /// EXIF orientations 1 to 8, each as how
  /// it moves x (right) and y (down):
  /// [xx, xy, yx, yy].
  private static let turns: [[Int]] = [
    [1, 0, 0, 1], [-1, 0, 0, 1],
    [-1, 0, 0, -1], [1, 0, 0, -1],
    [0, 1, 1, 0], [0, -1, 1, 0],
    [0, -1, -1, 0], [0, 1, -1, 0],
  ]

  /// Property types that say how a picture
  /// is coded, sized, colored, cropped,
  /// turned or used: all a clean copy keeps.
  static let lookTypes: Set<String> = [
    "hvcC", "av1C", "ispe", "pixi", "colr",
    "clap", "irot", "imir", "pasp", "clli",
    "mdcv", "cclv", "amve", "auxC", "lsel",
    "a1op", "a1lx", "rloc",
  ]

  /// The auxiliary pictures a clean copy
  /// keeps, by type: alpha, needed to show
  /// the picture, and Apple's HDR gain
  /// map. Depth maps and mattes go.
  private static let auxiliaries = [
    "urn:mpeg:mpegB:cicp:systems:"
      + "auxiliary:alpha",
    "urn:mpeg:hevc:2015:auxid:1",
    "urn:com:apple:photo:2020:aux:"
      + "hdrgainmap",
  ]

  /// Item types that are pictures: coded
  /// (HEVC, AV1) or made of others (a grid,
  /// an overlay, an identity). Not JPEG
  /// items: one can hold its own metadata,
  /// which a copy couldn't check.
  private static let pictureTypes: Set = [
    "hvc1", "av01", "grid", "iovl", "iden",
  ]

  /// Whether item `id` is a picture.
  private func isPicture(
    _ id: UInt32
  ) -> Bool {
    item(id).map {
      Self.pictureTypes.contains($0.type)
    } ?? false
  }

  /// The items that make up the picture:
  /// the primary item, the tiles it's made
  /// of, and its alpha and HDR map, each
  /// with its own tiles; only pictures,
  /// never other items they point to.
  var pictureIDs: [UInt32] {
    var found: [UInt32] = []
    var next = [primary]
    while let id = next.popLast() {
      guard !found.contains(id),
        isPicture(id)
      else { continue }
      found.append(id)
      next += linked(from: id, "dimg")
      next += linking(to: id, "auxl")
        .filter(isKeptAuxiliary)
    }
    return found.sorted()
  }

  /// Whether item `id` is an auxiliary
  /// picture of a type a copy keeps.
  private func isKeptAuxiliary(
    _ id: UInt32
  ) -> Bool {
    let auxC = properties(of: id).first {
      $0.type == "auxC"
    }
    // A full box: version and flags, then
    // the type's name.
    var read = BoxReader(
      Array((auxC?.body ?? []).dropFirst(4))
    )
    return Self.auxiliaries.contains(
      read.text()
    )
  }

  /// Whether showing the picture needs an
  /// item that isn't a picture (as the
  /// primary item or a tile), or a picture
  /// item needs a property the app doesn't
  /// know: then no copy can be checked.
  var needsUnknown: Bool {
    let ids = pictureIDs
    let needed = [primary] + ids.flatMap {
      linked(from: $0, "dimg")
    }
    let odd = needed.contains {
      item($0) != nil && !isPicture($0)
    }
    let items = ids.compactMap(item)
    return odd || items.contains {
      $0.uses.contains { use in
        let box = properties[
          safe: use.index - 1
        ]
        let known = box.map {
          Self.lookTypes.contains($0.type)
        } ?? true
        return use.essential && !known
      }
    }
  }

  /// Thumbnails of the picture.
  var thumbnailIDs: [UInt32] {
    pictureIDs.flatMap {
      linking(to: $0, "thmb")
    }
    .filter { !pictureIDs.contains($0) }
  }

  /// EXIF items.
  var exifItems: [Item] {
    items.filter { $0.type == "Exif" }
  }

  /// XMP items.
  var xmpItems: [Item] {
    items.filter {
      $0.type == "mime"
        && $0.contentType
          == "application/rdf+xml"
    }
  }

  /// Items that are none of the above, and
  /// boxes and properties the app doesn't
  /// use or keep: other data.
  var otherCount: Int {
    let named = pictureIDs + thumbnailIDs
      + (exifItems + xmpItems).map(\.id)
    let items = items.filter {
      !named.contains($0.id)
    }
    return items.count + others.count
      + notes.count
  }

  /// Properties that don't change how the
  /// picture looks, such as a description:
  /// a copy leaves them out.
  var notes: [Box] {
    properties.filter {
      !Self.lookTypes.contains($0.type)
    }
  }

  /// The first EXIF item's fields, if any:
  /// its data starts with the offset to
  /// its TIFF header.
  var exif: Exif? {
    exifItems.lazy.compactMap { item in
      var read = BoxReader(item.data)
      let skip = try? read.number(4)
      guard let skip,
        (try? read.take(skip)) != nil
      else { return nil }
      return Exif(
        payload: Exif.prefix + read.rest
      )
    }
    .first
  }

  /// How the picture is turned, as an EXIF
  /// orientation (1 to 8): its rotation
  /// and mirror properties, in order.
  var turn: Int {
    let start = Self.turns[0]
    let moved = properties(of: primary)
      .reduce(start) { turned, box in
        switch box.type {
        case "irot":
          let byte = box.body.first ?? 0
          var done = turned
          // Each step turns 90°
          // counterclockwise (EXIF 8).
          for _ in 0..<Int(byte & 3) {
            done = times(Self.turns[7], done)
          }
          return done
        case "imir":
          let byte = box.body.first ?? 0
          let axis = Int(byte & 1)
          return times(
            Self.turns[axis == 0 ? 1 : 3],
            turned
          )
        default:
          return turned
        }
      }
    return (Self.turns.firstIndex(of: moved)
      ?? 0) + 1
  }

  /// The color profiles the picture uses
  /// (not color descriptions, "nclx").
  var profiles: [[UInt8]] {
    let kinds = ["prof", "rICC"].map {
      Array($0.utf8)
    }
    return properties(of: primary).filter {
      $0.type == "colr"
        && kinds.contains(
          Array($0.body.prefix(4))
        )
    }
    .map(\.body)
  }

  /// How many pixels the picture has, as
  /// its size property says: nil if it has
  /// none or a side is 0, `Int.max` if
  /// there are more than that.
  var pixels: Int? {
    let ispe = properties(of: primary)
      .first { $0.type == "ispe" }
    var read = BoxReader(ispe?.body ?? [])
    let size = try? (
      read.full(),
      read.number(4),
      read.number(4)
    )
    guard let size, size.1 > 0, size.2 > 0
    else { return nil }
    let area = size.1
      .multipliedReportingOverflow(
        by: size.2
      )
    return area.overflow
      ? Int.max : area.partialValue
  }

  /// Whether there's a picture to show:
  /// the primary item, with bytes or made
  /// of tiles.
  var hasPicture: Bool {
    guard let main = item(primary) else {
      return false
    }
    return !main.data.isEmpty
      || !linked(from: primary, "dimg")
        .isEmpty
  }

  /// `turns` matrices multiplied: `lhs`
  /// applied after `rhs`.
  private func times(
    _ lhs: [Int],
    _ rhs: [Int]
  ) -> [Int] {
    [
      lhs[0] * rhs[0] + lhs[1] * rhs[2],
      lhs[0] * rhs[1] + lhs[1] * rhs[3],
      lhs[2] * rhs[0] + lhs[3] * rhs[2],
      lhs[2] * rhs[1] + lhs[3] * rhs[3],
    ]
  }
}
