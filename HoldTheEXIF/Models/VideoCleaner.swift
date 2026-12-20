/// A change to a file: bytes written at a
/// place, or zeros.
struct Patch: Equatable {
  let start: Int
  /// What to write; nil writes `count`
  /// zeros.
  let bytes: [UInt8]?
  let count: Int
}

/// Makes a video's clean copy as changes to
/// a copy of the file, each the same size
/// as what it replaces, so nothing moves:
/// every metadata box becomes free space
/// with its contents zeroed, the headers'
/// times are set to 0, and timed metadata
/// samples are zeroed. The picture and
/// sound are never touched.
enum VideoCleaner {
  static func patches(
    _ file: VideoFile
  ) throws -> [Patch] {
    let free = BoxWriter.code("free")
    let boxes = file.metadata.flatMap {
      [
        Patch(
          start: $0.start + 4,
          bytes: free,
          count: 4
        ),
        zeros($0.body),
      ]
    }
    let samples = try file.timedTracks
      .flatMap { try file.samples(of: $0) }
      .map(zeros)
    let times = file.times.map(zeros)
    return (boxes + samples + times).sorted {
      $0.start < $1.start
    }
  }

  /// Zeros over `range`.
  private static func zeros(
    _ range: Range<Int>
  ) -> Patch {
    Patch(
      start: range.lowerBound,
      bytes: nil,
      count: range.count
    )
  }
}
