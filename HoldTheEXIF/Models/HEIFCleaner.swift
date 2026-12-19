import Foundation

extension Cleaner {
  /// `file` with only the items that make
  /// up the picture (`pictureIDs`), the
  /// properties they use but notes, and
  /// the links between them: no names,
  /// metadata, thumbnails or other boxes,
  /// and the handler's name blanked.
  /// Its rotation and mirroring are
  /// properties, so it stays upright.
  static func clean(
    _ file: HEIFFile
  ) -> HEIFFile {
    let keep = file.pictureIDs
    let kept = file.items.filter {
      keep.contains($0.id)
    }
    let used = Set(
      kept.flatMap { $0.uses.map(\.index) }
    )
    // Old places, in order, from 1.
    let places = file.properties.indices
      .map { $0 + 1 }
      .filter {
        used.contains($0)
          && !HEIFFile.noteTypes.contains(
            file.properties[$0 - 1].type
          )
      }
    let items = kept.map {
      moved($0, to: places)
    }
    let links = file.links.compactMap {
      remaining($0, keep)
    }
    // The handler's type, without a name.
    let handler = file.handler.prefix(12)
      + [UInt8](repeating: 0, count: 13)
    return HEIFFile(
      brands: file.brands,
      handler: Array(handler),
      primary: file.primary,
      items: items,
      properties: places.map {
        file.properties[$0 - 1]
      },
      links: links
    )
  }

  /// `link` between kept items only, or
  /// nil if none is left.
  private static func remaining(
    _ link: HEIFFile.Link,
    _ keep: [UInt32]
  ) -> HEIFFile.Link? {
    let ends = link.ends.filter(
      keep.contains
    )
    guard keep.contains(link.from),
      !ends.isEmpty
    else { return nil }
    return HEIFFile.Link(
      type: link.type,
      from: link.from,
      ends: ends
    )
  }

  /// `item` without its name, using the
  /// properties at `places` (old places,
  /// from 1) by their new places.
  private static func moved(
    _ item: HEIFFile.Item,
    to places: [Int]
  ) -> HEIFFile.Item {
    HEIFFile.Item(
      id: item.id,
      type: item.type,
      flags: item.flags,
      name: "",
      contentType: item.contentType,
      data: item.data,
      uses: item.uses.compactMap { use in
        places.firstIndex(of: use.index)
          .map {
            HEIFFile.Use(
              index: $0 + 1,
              essential: use.essential
            )
          }
      }
    )
  }
}
