/// Bytes read a part at a time, by place,
/// so a big file is never read whole.
protocol ByteSource {
  /// How many bytes there are.
  var size: Int { get }
  /// The bytes in `range`; throws if they
  /// can't all be read.
  func read(
    _ range: Range<Int>
  ) throws -> [UInt8]
}
