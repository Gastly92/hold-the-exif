import Foundation

extension HEIFFile {
  /// The picture as stored, all a clean
  /// copy keeps: the primary item, each
  /// picture item, the look properties they
  /// use (each once, in order of first
  /// use) and the links between them, in
  /// order. Bytes aren't copied: the arrays
  /// share the file's.
  struct Picture: Equatable {
    let primary: UInt32
    /// Items without names; their uses
    /// point into `properties`.
    let items: [Item]
    let properties: [Box]
    let links: [Link]
  }

  /// The picture, as a clean copy keeps it.
  var picture: Picture {
    let ids = pictureIDs
    var places: [Int: Int] = [:]
    var kept: [Box] = []
    // A use of a look property, by its
    // place among those kept.
    func moved(_ use: Use) -> Use? {
      guard let box = properties[
        safe: use.index - 1
      ],
        Self.lookTypes.contains(box.type)
      else { return nil }
      if places[use.index] == nil {
        kept.append(box)
        places[use.index] = kept.count
      }
      return Use(
        index: places[use.index] ?? 0,
        essential: use.essential
      )
    }
    let items = ids.compactMap(item).map {
      Item(
        id: $0.id,
        type: $0.type,
        flags: $0.flags,
        name: "",
        contentType: nil,
        data: $0.data,
        uses: $0.uses.compactMap(moved)
      )
    }
    return Picture(
      primary: primary,
      items: items,
      properties: kept,
      links: links.compactMap {
        $0.within(ids)
      }
    )
  }
}

extension HEIFFile.Link {
  /// This link between `ids` only, or nil
  /// if none is left.
  func within(_ ids: [UInt32]) -> Self? {
    let kept = ends.filter(ids.contains)
    guard ids.contains(from), !kept.isEmpty
    else { return nil }
    return Self(
      type: type, from: from, ends: kept
    )
  }
}
