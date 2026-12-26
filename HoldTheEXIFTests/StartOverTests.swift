@testable import HoldTheEXIF
import XCTest

/// Start Over: when it asks first.
@MainActor
final class StartOverTests: XCTestCase {
  private let folder = FileManager.default
    .temporaryDirectory
    .appending(path: UUID().uuidString)

  private var exports: Exports {
    Exports(folder: folder)
  }

  override func tearDown() {
    try? FileManager.default
      .removeItem(at: folder)
  }

  /// Start Over goes back at once from a
  /// photo, and asks first once there's a
  /// copy to delete.
  func testAsksBeforeDeletingACopy()
    async throws {
    let session = Session(store: exports)
    await session.open(
      SamplePhoto.tagged,
      name: nil,
      request: session.request
    )
    session.clean()
    await session.working?.value
    // Asking deletes nothing: closing
    // the question leaves the copy.
    XCTAssertTrue(session.leave())
    let copy = try XCTUnwrap(session.copy)
    XCTAssertTrue(
      FileManager.default.fileExists(
        atPath: copy.url.path(
          percentEncoded: false
        )
      )
    )
    session.startOver()
    await session.clearing?.value
    await session.open(
      SamplePhoto.tagged,
      name: nil,
      request: session.request
    )
    XCTAssertFalse(session.leave())
    await session.clearing?.value
    XCTAssertTrue(session.isAtStart)
  }

  /// Only a copy that passed its check is
  /// worth asking about: not a failed one,
  /// nor a batch where none passed.
  func testAsksOnlyForCopiesThatPassed() {
    func holds(_ screen: ScreenID) -> Bool {
      screen.session(store: exports)
        .stage.holdsCopies
    }
    XCTAssertTrue(holds(.copy))
    XCTAssertFalse(holds(.unchecked))
    XCTAssertTrue(holds(.batch))
    XCTAssertTrue(holds(.batchMixed))
    let failed = Cleaned(
      number: 1,
      named: 1,
      outcome: .failure(.damaged)
    )
    XCTAssertFalse(
      Stage.batch([failed]).holdsCopies
    )
    XCTAssertFalse(
      Stage.batch([]).holdsCopies
    )
    // A video counts for the wording only
    // if its copy passed.
    let video = Cleaned(
      number: 1,
      named: 1,
      outcome: .failure(.damagedVideo),
      isVideo: true
    )
    XCTAssertFalse(
      Cleaned.passedVideo([video])
    )
    // A list is headed by what it holds.
    XCTAssertEqual(
      Cleaned.heading([failed]), "Photos"
    )
    XCTAssertEqual(
      Cleaned.heading([video]), "Videos"
    )
    XCTAssertEqual(
      Cleaned.heading([failed, video]),
      "Photos and Videos"
    )
  }

  /// A copy that couldn't be saved keeps
  /// its photo, so Try Again makes it.
  func testTriesAFailedCopyAgain() async {
    let session = ScreenID.notSaved
      .session(store: exports)
    XCTAssertEqual(
      session.problem, .notSaved
    )
    XCTAssertFalse(session.stage.holdsCopies)
    session.retry()
    await session.working?.value
    XCTAssertNotNil(session.copy)
    // Only a failed copy is tried again.
    let done = session.request
    session.retry()
    XCTAssertEqual(session.request, done)
  }
}
