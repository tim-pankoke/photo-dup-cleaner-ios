import XCTest

/// A Scan the User started with a tap goes on while another app is in front,
/// where iOS runs its continued task, and pauses as the app leaves where iOS
/// refuses it (spec 0002, The Scan in the background). The simulator runs no
/// continued task, so the Stand-ins run it or refuse it (`--continued-task`),
/// and the app goes on in the background for as long as UIKit grants it,
/// about half a minute, which it asks for until the Scan stops. iOS's own
/// task and its Live Activity are on the User's checklist for the iPhone.
///
/// The Stand-ins hold the Scan of the large Fixture once it is done with its
/// first `heldAfter` Photos, until the app leaves the foreground; from there,
/// the 80 Photos left take about ten seconds at the Fixture's pace.
final class ScanInTheBackgroundTests: XCTestCase {
  private static let heldAfter = 20

  override func setUp() {
    continueAfterFailure = false
  }

  /// The Stand-ins take ten seconds to read the library, so that a Scan that
  /// paused as the app left, and resumed on its return, shows no count for
  /// that long: a count shown at once is that of the Scan that went on,
  /// which keeps it while it reads the library again on the return.
  @MainActor
  func testATappedScanWhoseTaskIOSRunsGetsFurtherWhileAnotherAppIsInFront() throws {
    let app = XCUIApplication.onStandIns(
      fixture: "large", holdingTheScanAfter: Self.heldAfter, continuedTask: "runs")
    app.readTheLibrary(takingSeconds: Self.readingSeconds)
    app.launch()
    app.startAHeldScan(heldAfter: Self.heldAfter, of: 100, within: Self.untilTheLibraryIsRead)

    bringAnotherAppToTheFront(over: app)
    RunLoop.current.run(until: .now + 6)
    app.activate()

    let checked = try photosChecked(in: app, of: 100, within: Self.atOnce)
    XCTAssertGreaterThan(checked, Self.heldAfter, "the Scan got no further while away")
    screenshot("600-a-tapped-scan-got-further-while-another-app-was-in-front")
    app.assertTheScanEnds(analyzing: 100, of: 100)
  }

  /// Away for longer than the Photos left take, the Scan would be complete
  /// on the app's return had it gone on. The Stand-ins take ten seconds to
  /// read the library, so that the Scan the return resumes shows no count
  /// until then, and its first one is what the paused Scan saved.
  @MainActor
  func testAScanWhoseTaskIOSRefusesPausesWhileAnotherAppIsInFrontAndContinuesOnItsReturn()
    throws
  {
    let app = XCUIApplication.onStandIns(
      fixture: "large", holdingTheScanAfter: Self.heldAfter, continuedTask: "refuses")
    app.readTheLibrary(takingSeconds: Self.readingSeconds)
    app.launch()
    app.startAHeldScan(heldAfter: Self.heldAfter, of: 100, within: Self.untilTheLibraryIsRead)

    bringAnotherAppToTheFront(over: app)
    RunLoop.current.run(until: .now + 12)
    app.activate()

    XCTAssertTrue(app.wait(for: .runningForeground, timeout: 10))
    XCTAssertTrue(app.lookingThroughThePhotos.waitForExistence(timeout: Self.atOnce))
    XCTAssertTrue(app.buttons["Cancel"].exists)
    let checked = try photosChecked(in: app, of: 100)
    XCTAssertGreaterThanOrEqual(checked, Self.heldAfter)
    XCTAssertLessThan(checked, 100, "the Scan went on while away")
    screenshot("601-a-scan-whose-task-ios-refused-paused-while-away-and-continues-on-the-return")
    app.assertTheScanEnds(analyzing: 100, of: 100)
    screenshot("602-the-continued-scan-completes-the-library")
  }

  /// How long the Stand-ins take to read the library.
  private static let readingSeconds = 10
  /// How long a test waits for what shows at once on the app's return: less
  /// than the Stand-ins take to read the library.
  private static let atOnce: TimeInterval = 5
  /// How long a test waits for Find Similar Photos, which shows once the app
  /// has checked the library, and then until the Scan it starts is done with
  /// the first `heldAfter` Photos, after it read the library: each reading
  /// takes the Stand-ins `readingSeconds`, on a slow runner too.
  private static let untilTheLibraryIsRead: TimeInterval = 60
}
