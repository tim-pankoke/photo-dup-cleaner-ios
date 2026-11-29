import XCTest

/// The app on the simulator's own library, read through the PhotoKit adapter
/// (spec 0001, The photo library protocol), where iOS's own alert asks for
/// Access (ADR 0003): the smoke test, which analyzes with the Stand-in
/// analyzer, the app as the iPhone runs it, without a launch argument, and
/// iOS's alert denied.
///
/// They run on the stock photos of a new simulator alone, which no UI test
/// changes (`docs/research/vision-photokit-swiftdata-in-tests.md`): each
/// checks the count that iOS's alert gives, and fails before the app reads
/// anything where it is another, since a library of other photos may be a
/// person's. No test keeps a screenshot of iOS's alert, since it shows four
/// of the library's photos, which are Apple's, and no photo enters the repo
/// that is not generated or in the public domain (CLAUDE.md, Data and
/// secrets). An alert left unanswered, as by a test that fails, would stay
/// on the screen after the app, into every later test and run on the
/// simulator; so each test answers it "Don’t Allow" once it is done.
final class RealLibraryTests: XCTestCase {
  /// The photos a new simulator's library holds.
  private static let stockPhotos = 6

  override func setUp() {
    continueAfterFailure = false
    addTeardownBlock { @MainActor in
      let alert = XCUIApplication.springboard.alerts.firstMatch
      if alert.exists { alert.answer("Don’t Allow") }
    }
  }

  /// The smoke test of spec 0001. Vision gives no usable results in the
  /// simulator (ADR 0003), so it analyzes with the Stand-in analyzer, which
  /// analyzes a Photo only where its thumbnail came: that the Scan analyzes
  /// every Photo shows that PhotoKit loaded each one's. The stock photos all
  /// show different things, so they form no Cluster.
  @MainActor
  func testTheSmokeTestScansTheSimulatorsOwnLibraryThroughPhotoKit() throws {
    let app = XCUIApplication.onTheSimulatorsLibrary("--stand-in-analyzer")
    app.launch()

    let alert = firstScanAsksForAccess(in: app)
    let photos = try stockPhotos(in: alert)
    XCTAssertGreaterThan(photos, 0)
    alert.answer("Allow Full Access")

    XCTAssertTrue(app.photosAnalyzed("\(photos)", of: photos).waitForExistence(timeout: 60))
    XCTAssertFalse(app.notAnalyzed(matching: "[0-9]+ Photos?").exists)
    // The stock photos are on the simulator: none came from iCloud.
    XCTAssertFalse(app.fetchedFromICloud(matching: "[0-9]+ Photos?").exists)
    XCTAssertEqual(app.clusters.count, 0)
    screenshot("27-the-smoke-test-scans-the-simulators-own-library")
  }

  /// Without a launch argument, the app runs as on the iPhone: on the
  /// PhotoKit adapter, with the Vision analyzer. Vision analyzes nothing in
  /// the simulator (ADR 0003), so the Scan counts every Photo of the library
  /// as not analyzed, where the Stand-in analyzer analyzes them all, as the
  /// smoke test shows.
  @MainActor
  func testWithoutALaunchArgumentTheAppScansTheRealLibraryWithVision() throws {
    let app = XCUIApplication.onTheSimulatorsLibrary()
    app.launch()

    let alert = firstScanAsksForAccess(in: app)
    let photos = try stockPhotos(in: alert)
    alert.answer("Allow Full Access")

    XCTAssertTrue(app.photosAnalyzed("0", of: photos).waitForExistence(timeout: 60))
    XCTAssertTrue(app.notAnalyzed(matching: "\(photos) Photos?").exists)
    screenshot("04-without-a-launch-argument")
  }

  /// The adapter reports iOS's answer as the model expects it: the screen of
  /// denied Access, which offers no Scan.
  @MainActor
  func testDeniedInIOSsAlertTheAppExplainsThatNothingCanBeScanned() {
    let app = XCUIApplication.onTheSimulatorsLibrary()
    app.launch()

    firstScanAsksForAccess(in: app).answer("Don’t Allow")

    XCTAssertTrue(app.staticTexts["No Access to Photos"].waitForExistence(timeout: 10))
    XCTAssertFalse(app.buttons["Scan"].exists)
    screenshot("28-denied-in-ios-alert-the-app-explains-why-nothing-is-scanned")
  }

  /// Taps Scan before the first Scan, where iOS has not yet asked for
  /// Access, and returns iOS's alert, which asks only then.
  @MainActor
  private func firstScanAsksForAccess(in app: XCUIApplication) -> XCUIElement {
    let scan = app.buttons["Scan"]
    XCTAssertTrue(scan.waitForExistence(timeout: 10))
    XCTAssertTrue(app.staticTexts["No Clusters Yet"].exists)
    let alert = XCUIApplication.springboard.alerts.firstMatch
    XCTAssertFalse(alert.exists)

    scan.tap()
    XCTAssertTrue(alert.waitForExistence(timeout: 10))
    return alert
  }

  /// How many Photos the library holds, as iOS's alert says, such as
  /// "6 Photos": the stock photos alone, or the test fails.
  @MainActor
  private func stockPhotos(in alert: XCUIElement) throws -> Int {
    let count = alert.staticText(matching: "[0-9]+ Photos?")
    XCTAssertTrue(count.waitForExistence(timeout: 5))
    let photos = try XCTUnwrap(Int(count.label.prefix { $0.isNumber }))
    XCTAssertEqual(
      photos, Self.stockPhotos,
      "The simulator's library holds other photos than its stock photos, which may be a person's")
    return photos
  }
}

extension XCUIElement {
  /// Taps the button of iOS's alert, until the alert goes: it is there for
  /// XCUITest before it has appeared on the screen, and a tap until then
  /// goes nowhere.
  @MainActor
  fileprivate func answer(_ button: String) {
    for _ in 0..<5 {
      buttons[button].tap()
      if waitForNonExistence(timeout: 2) { return }
    }
    XCTFail("iOS's alert stayed after five taps on “\(button)”")
  }
}

extension XCUIApplication {
  /// The app on the simulator's own library, with the launch arguments given,
  /// where iOS has not yet asked it for Access, as on a new simulator: a grant
  /// would last until the simulator is erased.
  @MainActor
  fileprivate static func onTheSimulatorsLibrary(_ arguments: String...) -> XCUIApplication {
    let app = XCUIApplication()
    app.launchArguments = arguments
    app.resetAuthorizationStatus(for: .photos)
    return app
  }
}
