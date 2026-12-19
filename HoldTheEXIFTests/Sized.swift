@testable import HoldTheEXIF

extension SamplePhoto {
  /// `plain` with a frame header saying
  /// it's `width` × `height` pixels.
  static func sized(
    width: Int,
    height: Int
  ) throws -> [UInt8] {
    let file = try JPEGFile(bytes: plain)
    let parts = file.segments.map {
      guard $0.marker == 0xC0 else {
        return $0
      }
      var head = $0.payload
      head[1] = UInt8(height >> 8)
      head[2] = UInt8(height & 0xFF)
      head[3] = UInt8(width >> 8)
      head[4] = UInt8(width & 0xFF)
      return JPEGFile.Segment(
        marker: 0xC0,
        payload: head
      )
    }
    return JPEGFile(
      segments: parts,
      trailer: file.trailer
    )
    .bytes
  }
}
