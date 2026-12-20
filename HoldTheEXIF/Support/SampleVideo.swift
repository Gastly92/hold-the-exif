import Foundation

/// A made-up MOV video, like `SamplePhoto`'s
/// photos: no real person's video or data.
/// Its samples are filler, not a playable
/// picture: the app reads a video's
/// structure, never its frames.
extension SamplePhoto {
  /// Where the picture's two samples start:
  /// after the file type (20 bytes) and the
  /// media box's header.
  private static let pictureAt = 28
  /// Where the timed metadata sample
  /// starts, after the picture's.
  private static let timedAt = 128
  /// 2024-05-01 08:00 UTC, in seconds from
  /// QuickTime's epoch (1904).
  private static let made = 3_797_395_200
  /// A place in ISO 6709.
  private static let spot =
    "+48.8567+002.3508+035.000/"

  /// A 5-second, 1920 × 1080 video turned
  /// 90° clockwise, with a location, dates,
  /// camera and lens, software, XMP, an
  /// identifier, other Apple metadata, a
  /// timed metadata track and a top-level
  /// UUID box.
  static var taggedVideo: [UInt8] {
    video(tagged: true)
  }

  /// The same picture with no metadata,
  /// times or turn.
  static var plainVideo: [UInt8] {
    video(tagged: false)
  }

  private static func video(
    tagged: Bool
  ) -> [UInt8] {
    let type = BoxWriter.box(
      "ftyp",
      BoxWriter.code("qt  ")
        + BoxWriter.number(0x200, 4)
        + BoxWriter.code("qt  ")
    )
    let samples = (0..<116).map {
      UInt8($0)
    }
    let media = BoxWriter.box(
      "mdat",
      samples
    )
    var movie = header(tagged: tagged)
      + track(tagged: tagged)
    if tagged {
      movie += timed + userData + appleMeta
    }
    let extra = tagged
      ? BoxWriter.box(
        "uuid",
        Array(repeating: 0xBE, count: 16)
          + Array("<x:xmpmeta/>".utf8)
      )
      : []
    return type + media
      + BoxWriter.box("moov", movie) + extra
  }

  /// The movie header: 600 units a second,
  /// 5 seconds long.
  private static func header(
    tagged: Bool
  ) -> [UInt8] {
    let time = tagged ? made : 0
    return BoxWriter.full(
      "mvhd",
      number(time) + number(time)
        + number(600) + number(3000)
        + number(0x10000)
        + BoxWriter.number(0x100, 2)
        + zeros(10) + matrix(turned: false)
        + zeros(24) + number(3)
    )
  }

  /// The picture track: two 50-byte
  /// samples in one chunk.
  private static func track(
    tagged: Bool
  ) -> [UInt8] {
    let time = tagged ? made : 0
    let head = BoxWriter.full(
      "tkhd",
      version: 0,
      flags: 3,
      number(time) + number(time)
        + number(1) + zeros(4)
        + number(3000) + zeros(16)
        + matrix(turned: tagged)
        + number(1920 << 16)
        + number(1080 << 16)
    )
    let table = sampleTable(
      entry: "avc1",
      sizes: [50, 50],
      at: pictureAt
    )
    // A track's own metadata box, with a
    // handler but no list.
    let note = tagged
      ? BoxWriter.box(
        "meta",
        handler("mdta")
      )
      : []
    return BoxWriter.box(
      "trak",
      head + media(
        time: time,
        handler: "vide",
        table: table
      ) + note
    )
  }

  /// A timed metadata track: one 16-byte
  /// sample after the picture's.
  private static var timed: [UInt8] {
    let head = BoxWriter.full(
      "tkhd",
      number(made) + number(made)
        + number(2) + zeros(4)
        + number(3000) + zeros(16)
        + matrix(turned: false) + zeros(8)
    )
    let table = sampleTable(
      entry: "mebx",
      sizes: [16],
      at: timedAt
    )
    return BoxWriter.box(
      "trak",
      head + media(
        time: made,
        handler: "meta",
        table: table
      )
    )
  }

  /// QuickTime user data: location,
  /// camera, software and XMP, an iTunes
  /// list naming the encoder, and the 4
  /// zero bytes that may end a list.
  private static var userData: [UInt8] {
    let items = [
      ("©xyz", spot),
      ("©mak", "Apple"),
      ("©mod", "iPhone 15 Pro"),
      ("©swr", "17.4"),
    ].flatMap { key, value in
      let text = Array(value.utf8)
      return BoxWriter.box(
        key,
        BoxWriter.number(text.count, 2)
          + BoxWriter.number(0x55C4, 2)
          + text
      )
    }
    let xmp = BoxWriter.box(
      "XMP_", Array("<?xpacket?>".utf8)
    )
    let list = BoxWriter.box(
      "ilst",
      BoxWriter.box("©too", data("Lavf60"))
    )
    let tunes = BoxWriter.full(
      "meta", handler("mdir") + list
    )
    return BoxWriter.box(
      "udta", items + xmp + tunes + zeros(4)
    )
  }

  /// Apple's metadata: keys named in a keys
  /// box, values in a list numbered by
  /// key; one value isn't text.
  private static var appleMeta: [UInt8] {
    let prefix = "com.apple.quicktime."
    let pairs: [(String, String?)] = [
      ("location.ISO6709", spot),
      ("make", "Apple"),
      ("model", "iPhone 15 Pro"),
      ("software", "17.4"),
      (
        "creationdate",
        "2024-05-01T10:00:00+0200"
      ),
      ("content.identifier", "4E1A2B3C"),
      (
        "camera.lens_model",
        "iPhone 15 Pro back camera"
      ),
      (
        "full-frame-rate-playback-intent",
        nil
      ),
    ]
    let keys = pairs.flatMap { key, _ in
      let name = Array((prefix + key).utf8)
      let size = name.count + 8
      return BoxWriter.number(size, 4)
        + BoxWriter.code("mdta") + name
    }
    let rows = zip(1..., pairs)
    let items = rows.flatMap { num, pair in
      let value = pair.1.map(data)
        ?? BoxWriter.box(
          "data",
          BoxWriter.number(21, 4) + zeros(5)
        )
      let type = String(
        bytes: BoxWriter.number(num, 4),
        encoding: .isoLatin1
      )
      return BoxWriter.box(type ?? "", value)
    }
    return BoxWriter.box(
      "meta",
      handler("mdta")
        + BoxWriter.full(
          "keys", number(pairs.count) + keys
        )
        + BoxWriter.box("ilst", items)
    )
  }

  /// A media box: its header, handler and
  /// sample table.
  private static func media(
    time: Int,
    handler type: String,
    table: [UInt8]
  ) -> [UInt8] {
    let head = BoxWriter.full(
      "mdhd",
      number(time) + number(time)
        + number(600) + number(3000)
        + BoxWriter.number(0x55C4, 2)
        + zeros(2)
    )
    let info = BoxWriter.box(
      "minf", BoxWriter.box("stbl", table)
    )
    return BoxWriter.box(
      "mdia", head + handler(type) + info
    )
  }

  /// A sample table: one description, and
  /// samples of `sizes` in one chunk at
  /// `at`.
  private static func sampleTable(
    entry: String,
    sizes: [Int],
    at start: Int
  ) -> [UInt8] {
    let count = sizes.count
    return BoxWriter.full(
      "stsd",
      number(1)
        + BoxWriter.box(entry, zeros(78))
    )
      + BoxWriter.full(
        "stts", number(1) + number(count)
          + number(600)
      )
      + BoxWriter.full(
        "stsc",
        number(1) + number(1) + number(count)
          + number(1)
      )
      + BoxWriter.full(
        "stsz",
        number(0) + number(count)
          + sizes.flatMap(number)
      )
      + BoxWriter.full(
        "stco", number(1) + number(start)
      )
  }

  /// A handler box of `type`, e.g. "vide".
  private static func handler(
    _ type: String
  ) -> [UInt8] {
    BoxWriter.full(
      "hdlr",
      zeros(4) + BoxWriter.code(type)
        + zeros(13)
    )
  }

  /// A data box holding `text` as UTF-8.
  private static func data(
    _ text: String
  ) -> [UInt8] {
    BoxWriter.box(
      "data",
      number(1) + zeros(4) + Array(text.utf8)
    )
  }

  /// A display matrix: as it is, or turned
  /// 90° clockwise.
  private static func matrix(
    turned: Bool
  ) -> [UInt8] {
    let one = 0x10000
    let minus = 0xFFFF_0000
    let corner = turned
      ? [0, one, 0, minus, 0, 0]
      : [one, 0, 0, 0, one, 0]
    return (corner + [0, 0, 0x4000_0000])
      .flatMap(number)
  }

  /// `value` in 4 big-endian bytes.
  private static func number(
    _ value: Int
  ) -> [UInt8] {
    BoxWriter.number(value, 4)
  }

  /// `count` zero bytes.
  private static func zeros(
    _ count: Int
  ) -> [UInt8] {
    Array(repeating: 0, count: count)
  }
}
