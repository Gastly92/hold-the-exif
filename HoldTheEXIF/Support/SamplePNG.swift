import Foundation

/// Made-up PNGs, like `SamplePhoto`'s
/// JPEGs: no real person's photo or data,
/// the pixels drawn here.
extension SamplePhoto {
  /// The picture's width, in pixels.
  private static let wide = 48
  /// Its height.
  private static let high = 32
  /// A text all three samples hold.
  private static let editor = text(
    "Software", "Sample Editor 2.1"
  )

  /// A 48 × 32 PNG of the same picture
  /// (sky, grass and a red square), with
  /// only its header and pixels.
  static var plainPNG: [UInt8] {
    PNGFile(chunks: [header, pixels]).bytes
  }

  /// `plainPNG` with every kind of
  /// metadata a PNG holds: EXIF (the JPEG
  /// sample's, turned 90°), XMP, texts
  /// (one compressed), a time, a private
  /// chunk and bytes after its end; and a
  /// pixel size, which is kept.
  static var taggedPNG: [UInt8] {
    let xmp = Array(PNGFile.xmpKey.utf8)
      + [0, 0, 0, 0, 0] + xmpPacket
    let note = Array("Description".utf8)
      + [0, 0] + zlib(
        Array("A made-up picture".utf8)
      )
    return PNGFile(
      chunks: [
        header,
        .init(
          type: "pHYs",
          data: [0, 0, 11, 19, 0, 0, 11, 19]
            + [1]
        ),
        .init(
          type: "eXIf",
          data: Array(exif.dropFirst(6))
        ),
        .init(type: "iTXt", data: xmp),
        editor,
        text("Author", "Alex Example"),
        text("Comment", "Sample photo"),
        .init(type: "zTXt", data: note),
        .init(
          type: "tIME",
          data: [0x07, 0xEA, 1, 16]
            + [18, 5, 12]
        ),
        .init(
          type: "prVt",
          data: Array("Private note".utf8)
        ),
        pixels,
      ],
      trailer: Array("More data".utf8)
    )
    .bytes
  }

  /// `plainPNG` turned 90°, with one more
  /// EXIF field and a text: few enough
  /// chunks to fit on one screen.
  static var turnedPNG: [UInt8] {
    let main = TIFFDirectory(fields: [
      (0x0112, .short(6)),
      (0x9000, .bytes(Array("0232".utf8))),
    ])
    return PNGFile(chunks: [
      header,
      .init(
        type: "eXIf",
        data: TIFFWriter.bytes(main)
      ),
      editor,
      pixels,
    ])
    .bytes
  }

  /// The header: 48 × 32, 8-bit RGB.
  private static var header: PNGFile.Chunk {
    .init(
      type: "IHDR",
      data: [0, 0, 0, UInt8(wide)]
        + [0, 0, 0, UInt8(high)]
        + [8, 2, 0, 0, 0]
    )
  }

  /// The pixels, row by row (each starting
  /// with filter 0), compressed.
  private static var pixels: PNGFile.Chunk {
    let rows: [UInt8] = (0..<high)
      .flatMap { row in
        [0] + (0..<wide).flatMap {
          color(column: $0, row: row)
        }
      }
    return .init(
      type: "IDAT", data: zlib(rows)
    )
  }

  /// The color at `column`, `row`: a red
  /// square on sky over grass.
  private static func color(
    column: Int,
    row: Int
  ) -> [UInt8] {
    if (20..<28).contains(column),
      (8..<16).contains(row) {
      return [200, 40, 40]
    }
    return row < 20
      ? [135, 190, 235] : [80, 160, 70]
  }

  /// A text chunk: `key`, then `value`.
  private static func text(
    _ key: String,
    _ value: String
  ) -> PNGFile.Chunk {
    .init(
      type: "tEXt",
      data: Array(key.utf8) + [0]
        + Array(value.utf8)
    )
  }

  /// `data` in a zlib stream, stored as
  /// it is (one block, under 64 KB), as
  /// PNG compresses.
  private static func zlib(
    _ data: [UInt8]
  ) -> [UInt8] {
    let count = data.count
    let length = [
      UInt8(count & 0xFF), UInt8(count >> 8),
    ]
    let block = [1] + length
      + length.map { ~$0 } + data
    var low = 1
    var top = 0
    for byte in data {
      low = (low + Int(byte)) % 65_521
      top = (top + low) % 65_521
    }
    let sum = top << 16 | low
    let check = [24, 16, 8, 0].map {
      UInt8((sum >> $0) & 0xFF)
    }
    return [0x78, 0x01] + block + check
  }
}
