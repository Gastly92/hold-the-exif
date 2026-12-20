import Foundation

extension Inspection.Reading {
  /// What a JPEG holds, from its segments.
  init(_ file: JPEGFile) {
    let found = file.segments
      .lazy
      .filter { Role($0) == .exif }
      .compactMap {
        Exif(payload: $0.payload)
      }
      .first
    let roles = file.segments.map(Role.init)
    func count(_ role: Role) -> Int {
      roles.filter { $0 == role }.count
    }
    let jfxx = roles.contains(.jfifThumbnail)
    let jfif = file.segments.contains(
      where: Self.jfifThumbnail
    )
    let thumbnails = [jfxx, jfif]
      .filter(\.self)
    parts = file.segments.map {
      Inspection.Part(
        name: JPEGFile.Segment.name(
          $0.marker
        ),
        role: Role($0),
        size: $0.payload.count
          + $0.scan.count
      )
    }
    exif = found
    turn = found?.orientation ?? 1
    counts = [
      .xmp: count(.xmp),
      .iptc: count(.iptc),
      .comment: count(.comment),
      .otherData: count(.otherApp),
      .colorProfile: count(.colorProfile),
      .thumbnail: thumbnails.count,
    ]
    notes = [:]
    picture = .jpeg(file.imageBytes)
    profiles = file.segments
      .filter { Role($0) == .colorProfile }
      .map(\.payload)
    trailer = file.trailer.count
  }

  /// What a HEIF photo holds, from its
  /// items, properties and boxes.
  init(_ file: HEIFFile) {
    let main = file.pictureIDs
    let thumbnails = file.thumbnailIDs
    let exifs = file.exifItems.map(\.id)
    let xmps = file.xmpItems.map(\.id)
    let items = file.items.map { item in
      let id = item.id
      let role: Role = if main.contains(id) {
        .image
      } else if thumbnails.contains(id) {
        .thumbnail
      } else if exifs.contains(id) {
        .exif
      } else if xmps.contains(id) {
        .xmp
      } else {
        .otherApp
      }
      return Inspection.Part(
        name: item.type,
        role: role,
        size: item.data.count
      )
    }
    let boxes = file.notes + file.others
    parts = items + boxes.map {
      Inspection.Part(
        name: $0.type,
        role: .otherApp,
        size: $0.body.count
      )
    }
    exif = file.exif
    turn = file.turn
    counts = [
      .xmp: xmps.count,
      .colorProfile: file.profiles.count,
      .otherData: file.otherCount,
      .thumbnail: thumbnails.count,
    ]
    notes = [:]
    picture = .heif(file.picture)
    profiles = file.profiles
    trailer = 0
  }

  /// Whether `segment` is a JFIF header
  /// holding a thumbnail: a width, height
  /// or pixels after its first 12 bytes
  /// (ITU T.871).
  private static func jfifThumbnail(
    _ segment: JPEGFile.Segment
  ) -> Bool {
    let thumb = segment.payload.dropFirst(12)
    let any = thumb.count > 2
      || thumb.contains { $0 != 0 }
    return Role(segment) == .jfif && any
  }
}
