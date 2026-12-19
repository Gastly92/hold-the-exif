@testable import HoldTheEXIF
import ImageIO
import SwiftUI
import UniformTypeIdentifiers
import XCTest

/// Checks the app's reading and cleaning
/// against Apple's own reader (ImageIO),
/// with a photo ImageIO writes: turned, in
/// a wide color profile, with a location
/// and camera details.
final class ImageIOTests: XCTestCase {
  private typealias Info = [CFString: Any]

  private let gpsKey =
    kCGImagePropertyGPSDictionary
  private let tiffKey =
    kCGImagePropertyTIFFDictionary
  private let exifKey =
    kCGImagePropertyExifDictionary
  private let turnKey =
    kCGImagePropertyOrientation

  /// What ImageIO reads in `bytes`.
  private func info(
    _ bytes: [UInt8]
  ) -> Info {
    let data = Data(bytes) as CFData
    let source = CGImageSourceCreateWithData(
      data, nil
    )
    let found = source.flatMap {
      CGImageSourceCopyPropertiesAtIndex(
        $0, 0, nil
      )
    }
    return found as? Info ?? [:]
  }

  /// One of ImageIO's dictionaries in
  /// `info`.
  private func part(
    _ key: CFString,
    of info: Info
  ) -> Info? {
    info[key] as? Info
  }

  /// A Display P3 picture, small unless
  /// asked.
  private func picture(
    width: Int = 40,
    height: Int = 30
  ) throws -> CGImage {
    let space = try XCTUnwrap(
      CGColorSpace(
        name: CGColorSpace.displayP3
      )
    )
    let context = try XCTUnwrap(
      CGContext(
        data: nil,
        width: width,
        height: height,
        bitsPerComponent: 8,
        bytesPerRow: 0,
        space: space,
        bitmapInfo: CGImageAlphaInfo
          .noneSkipLast.rawValue
      )
    )
    context.setFillColor(
      CGColor(
        red: 0.9,
        green: 0.3,
        blue: 0.1,
        alpha: 1
      )
    )
    context.fill(
      CGRect(
        x: 0, y: 0, width: 20, height: 30
      )
    )
    return try XCTUnwrap(context.makeImage())
  }

  /// `picture()` turned (EXIF orientation
  /// 6), written by ImageIO with a
  /// location, camera and date.
  private func written(
    width: Int = 40,
    height: Int = 30
  ) throws -> [UInt8] {
    let data = NSMutableData()
    let type = UTType.jpeg.identifier
    let out = try XCTUnwrap(
      CGImageDestinationCreateWithData(
        data, type as CFString, 1, nil
      )
    )
    let gps: Info = [
      kCGImagePropertyGPSLatitude: 51.5,
      kCGImagePropertyGPSLatitudeRef: "N",
      kCGImagePropertyGPSLongitude: 0.12,
      kCGImagePropertyGPSLongitudeRef: "W",
    ]
    let tiff: Info = [
      kCGImagePropertyTIFFMake: "Northwind",
      kCGImagePropertyTIFFModel: "NW-9",
    ]
    let exif: Info = [
      kCGImagePropertyExifDateTimeOriginal:
        "2026:02:01 12:00:00",
    ]
    let thumbnail =
      kCGImageDestinationEmbedThumbnail
    let properties: Info = [
      turnKey: 6,
      gpsKey: gps,
      tiffKey: tiff,
      exifKey: exif,
      thumbnail: true,
    ]
    CGImageDestinationAddImage(
      out,
      try picture(
        width: width, height: height
      ),
      properties as CFDictionary
    )
    XCTAssertTrue(
      CGImageDestinationFinalize(out)
    )
    return [UInt8](data as Data)
  }

  /// The app finds what ImageIO wrote.
  func testReadsWhatImageIOWrites() throws {
    let bytes = try written()
    XCTAssertNotNil(
      part(gpsKey, of: info(bytes))
    )
    let opened = try Opening.inspect(bytes)
      .get()
    for kind: Kind in [
      .location, .camera, .date,
      .colorProfile, .orientation,
    ] {
      XCTAssertTrue(
        opened.has(kind), "\(kind)"
      )
    }
    let exif = try XCTUnwrap(opened.exif)
    XCTAssertEqual(exif.orientation, 6)
    let place = try XCTUnwrap(exif.location)
    XCTAssertEqual(
      place.latitude, 51.5, accuracy: 0.001
    )
    XCTAssertEqual(
      place.longitude, -0.12, accuracy: 0.001
    )
  }

  /// After cleaning, ImageIO finds none of
  /// it, but the same picture, turned the
  /// same way, in the same colors.
  func testCleansWhatImageIOWrites() throws {
    let bytes = try written()
    let before = info(bytes)
    let opened = try Opening.inspect(bytes)
      .get()
    let clean = Cleaner.clean(opened.file)
      .bytes
    let after = info(clean)
    XCTAssertNil(part(gpsKey, of: after))
    let tiff = part(tiffKey, of: after)
    let make = kCGImagePropertyTIFFMake
    XCTAssertNil(tiff?[make])
    let exif = part(exifKey, of: after)
    let taken =
      kCGImagePropertyExifDateTimeOriginal
    XCTAssertNil(exif?[taken])
    XCTAssertEqual(after[turnKey] as? Int, 6)
    for key in [
      kCGImagePropertyPixelWidth,
      kCGImagePropertyPixelHeight,
      kCGImagePropertyProfileName,
    ] {
      XCTAssertEqual(
        after[key] as? NSObject,
        before[key] as? NSObject
      )
    }
    let report = Report(
      before: opened,
      after: try Opening.inspect(clean).get()
    )
    XCTAssertTrue(report.isClean)
  }

  /// ImageIO reads the app's own sample
  /// the way the app does, and its copy
  /// without the details.
  func testAgreesOnTheSample() throws {
    let sample = SamplePhoto.tagged
    let before = info(sample)
    XCTAssertNotNil(part(gpsKey, of: before))
    let make = part(tiffKey, of: before)?[
      kCGImagePropertyTIFFMake
    ]
    XCTAssertEqual(
      make as? String, "Northwind"
    )
    let file = try JPEGFile(bytes: sample)
    let clean = Cleaner.clean(file).bytes
    let after = info(clean)
    XCTAssertNil(part(gpsKey, of: after))
    let left = part(tiffKey, of: after)?[
      kCGImagePropertyTIFFMake
    ]
    XCTAssertNil(left)
    XCTAssertEqual(after[turnKey] as? Int, 6)
    let width = kCGImagePropertyPixelWidth
    XCTAssertEqual(
      after[width] as? Int,
      before[width] as? Int
    )
  }

  /// A full-size iPhone photo (48
  /// megapixels), turned, picked in Files:
  /// it opens with a small preview, upright,
  /// and its copy checks out.
  @MainActor
  func testOpensAFullSizePhoto()
    async throws {
    let width = 8064
    let height = 6048
    let folder = FileManager.default
      .temporaryDirectory
      .appending(path: UUID().uuidString)
    defer {
      try? FileManager.default
        .removeItem(at: folder)
    }
    try FileManager.default.createDirectory(
      at: folder,
      withIntermediateDirectories: true
    )
    let url = folder.appending(path: "A.jpg")
    let bytes = try written(
      width: width, height: height
    )
    try Data(bytes).write(to: url)
    let session = Session(
      store: Exports(
        folder: folder.appending(path: "Out")
      )
    )
    session.receive(.file(url))
    await session.working?.value
    let photo = try XCTUnwrap(session.photo)
    XCTAssertEqual(
      photo.inspection.file.pixels,
      width * height
    )
    let shown = photo.drawing
    XCTAssertLessThanOrEqual(
      shown.image.width * shown.image.height,
      Picture.limit
    )
    XCTAssertEqual(shown.orientation, .right)
    session.clean()
    await session.working?.value
    let copy = try XCTUnwrap(session.copy)
    XCTAssertTrue(copy.report.isClean)
    XCTAssertEqual(
      copy.drawing.image.width,
      shown.image.width
    )
  }
}
