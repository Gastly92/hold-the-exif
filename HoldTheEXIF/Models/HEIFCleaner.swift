import Foundation

extension Cleaner {
  /// `file` with only its picture
  /// (`HEIFFile.picture`): the items that
  /// make it up, without names, the look
  /// properties they use, and the links
  /// between them. No metadata, thumbnails,
  /// notes, depth maps or other boxes, and
  /// the handler's name blanked. Its
  /// rotation and mirroring are
  /// properties, so it stays upright.
  static func clean(
    _ file: HEIFFile
  ) -> HEIFFile {
    let picture = file.picture
    // The handler's type, without a name.
    let handler = file.handler.prefix(12)
      + [UInt8](repeating: 0, count: 13)
    return HEIFFile(
      brands: file.brands,
      handler: Array(handler),
      primary: picture.primary,
      items: picture.items,
      properties: picture.properties,
      links: picture.links
    )
  }
}
