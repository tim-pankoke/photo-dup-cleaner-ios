import XCTest

final class ClustersScreenTests: XCTestCase {
  /// How many Photos of the large Fixture its Scan is done with where the
  /// Stand-ins hold it (`holdTheScan(after:)`): it stays running at
  /// "20 of 100", however slow the runner, until the test cancels it or
  /// sends the app to the background. Every Photo of the Fixture can be
  /// analyzed, so these are its Photos analyzed too.
  private static let heldAfter = 20

  override func setUp() {
    continueAfterFailure = false
  }

  @MainActor
  func testAScanOfTheSmallFixtureShowsItsProgressAndThenHowManyPhotosItAnalyzed() {
    let app = XCUIApplication.onStandIns(fixture: "small")
    app.launch()

    XCTAssertTrue(app.staticTexts["No Clusters Yet"].waitForExistence(timeout: 10))
    XCTAssertTrue(app.buttons["Scan"].exists)
    screenshot("01-before-the-first-scan")

    app.buttons["Scan"].tap()
    let progress = app.progress(done: "([0-9]|1[01])", of: 12)
    XCTAssertTrue(progress.waitForExistence(timeout: 5))
    XCTAssertFalse(app.buttons["Scan"].exists)
    screenshot("02-a-scan-in-progress")

    XCTAssertTrue(app.staticTexts["12 of 12 Photos analyzed"].waitForExistence(timeout: 30))
    XCTAssertTrue(app.buttons["Scan"].exists)
    // Every Photo of the small Fixture is on the iPhone and can be analyzed.
    XCTAssertFalse(app.notAnalyzed(matching: "[0-9]+ Photos?").exists)
    XCTAssertFalse(app.fetchedFromICloud(matching: "[0-9]+ Photos?").exists)
    screenshot("03-after-the-scan")
  }

  @MainActor
  func testAScanShowsHowManyPhotosItCouldNotAnalyzeAndHowManyItFetchedFromICloud() {
    let app = XCUIApplication.onStandIns(fixture: "failing-and-icloud")
    app.launch()
    let scan = app.buttons["Scan"]
    XCTAssertTrue(scan.waitForExistence(timeout: 10))

    scan.tap()

    XCTAssertTrue(app.photosAnalyzed("10", of: 12).waitForExistence(timeout: 30))
    XCTAssertTrue(app.notAnalyzed(matching: "2 Photos").exists)
    XCTAssertTrue(app.fetchedFromICloud(matching: "2 Photos").exists)
    screenshot("12-a-scan-with-photos-not-analyzed-and-fetched-from-icloud")

    // The next Scan tries the two that failed again, and fetches nothing,
    // since the two from iCloud have their Analyses. So the line of those
    // fetched goes once it runs, and stays away.
    scan.tap()

    XCTAssertTrue(
      app.fetchedFromICloud(matching: "[0-9]+ Photos?").waitForNonExistence(timeout: 10))
    XCTAssertTrue(app.photosAnalyzed("10", of: 12).waitForExistence(timeout: 30))
    XCTAssertTrue(app.notAnalyzed(matching: "2 Photos").exists)
    XCTAssertFalse(app.fetchedFromICloud(matching: "[0-9]+ Photos?").exists)
    screenshot("13-the-next-scan-tries-the-photos-not-analyzed-again")
  }

  /// The Stand-ins hold the Scan once it is done with the Fixture's first
  /// four Photos, of which it could not analyze two and fetched one from
  /// iCloud: its bar and its text count the two not analyzed as done, at
  /// "4 of 12". The counts of Photos not analyzed and fetched from iCloud
  /// come once the Scan has stopped.
  @MainActor
  func testARunningScanShowsItsProgressOnlyAndItsTextCountsWhatItsBarCounts() throws {
    let app = XCUIApplication.onStandIns(fixture: "failing-and-icloud", holdingTheScanAfter: 4)
    app.launch()
    let scan = app.buttons["Scan"]
    XCTAssertTrue(scan.waitForExistence(timeout: 10))

    scan.tap()

    XCTAssertTrue(app.progress(done: "4", of: 12).waitForExistence(timeout: 30))
    let screen = try app.atOneInstant()
    screenshot("14-a-running-scan-counts-the-photos-it-could-not-analyze-as-done")
    XCTAssertTrue(screen.labels.contains("Scanning…"))
    XCTAssertTrue(screen.labels.contains("Cancel"))
    let text = try XCTUnwrap(screen.labels.first { $0.hasSuffix(" of 12") })
    let done = try XCTUnwrap(leadingNumber(of: text))
    // The bar's value is a percentage, "17%" or "17 %" by the locale.
    let bar = try XCTUnwrap(screen.bar.flatMap(leadingNumber(of:)))
    XCTAssertEqual(Double(bar), Double(done) / 12 * 100, accuracy: 1)
    XCTAssertFalse(
      screen.labels.contains {
        $0.hasSuffix("could not be analyzed") || $0.hasSuffix("fetched from iCloud")
      })

    app.buttons["Cancel"].tap()

    XCTAssertTrue(app.staticTexts["Scan Cancelled"].waitForExistence(timeout: 10))
    XCTAssertTrue(app.photosAnalyzed("2", of: 12).exists)
    XCTAssertTrue(app.notAnalyzed(matching: "2 Photos").exists)
    XCTAssertTrue(app.fetchedFromICloud(matching: "1 Photo").exists)
  }

  @MainActor
  func testWithoutALaunchArgumentAScanFindsAnEmptyLibrary() {
    let app = XCUIApplication()
    app.launch()

    let scan = app.buttons["Scan"]
    XCTAssertTrue(scan.waitForExistence(timeout: 10))
    scan.tap()

    XCTAssertTrue(app.staticTexts["0 of 0 Photos analyzed"].waitForExistence(timeout: 10))
    screenshot("04-without-a-launch-argument")
  }

  @MainActor
  func testACancelledScanShowsItsPartialCountAndTheNextScanCompletesIt() throws {
    let app = XCUIApplication.onStandIns(fixture: "large", holdingTheScanAfter: Self.heldAfter)
    app.launch()
    startAHeldScan(in: app)
    let scan = app.buttons["Scan"]
    let cancel = app.buttons["Cancel"]
    XCTAssertTrue(cancel.exists)
    screenshot("05-a-running-scan-with-its-cancel-button")
    cancel.tap()

    XCTAssertTrue(app.staticTexts["Scan Cancelled"].waitForExistence(timeout: 10))
    XCTAssertTrue(app.photosAnalyzed("\(Self.heldAfter)", of: 100).exists)
    XCTAssertFalse(cancel.exists)
    XCTAssertTrue(scan.exists)
    screenshot("06-a-cancelled-scan-with-its-partial-count")

    // The hold ended with the cancel, so this Scan runs at the Fixture's pace.
    scan.tap()
    let progress = app.progress(done: "[0-9]+", of: 100)
    XCTAssertTrue(progress.waitForExistence(timeout: 10))
    XCTAssertGreaterThanOrEqual(try XCTUnwrap(leadingNumber(of: progress.label)), Self.heldAfter)
    XCTAssertTrue(app.photosAnalyzed("100", of: 100).waitForExistence(timeout: 30))
    XCTAssertFalse(app.staticTexts["Scan Cancelled"].exists)
    screenshot("07-the-next-scan-completes-the-library")
  }

  @MainActor
  func testAScanPausesWhenTheAppLeavesTheForegroundAndContinuesWhenItReturns() throws {
    let app = XCUIApplication.onStandIns(fixture: "large", holdingTheScanAfter: Self.heldAfter)
    app.launch()
    startAHeldScan(in: app)

    sendToTheBackground(app)
    app.activate()

    // The hold ended with the pause, so the resumed Scan runs at the
    // Fixture's pace.
    XCTAssertTrue(app.wait(for: .runningForeground, timeout: 10))
    let continued = app.progress(done: "[0-9]+", of: 100)
    XCTAssertTrue(continued.waitForExistence(timeout: 10))
    XCTAssertGreaterThanOrEqual(try XCTUnwrap(leadingNumber(of: continued.label)), Self.heldAfter)
    XCTAssertTrue(app.staticTexts["Scanning…"].exists)
    XCTAssertTrue(app.buttons["Cancel"].exists)
    screenshot("08-a-scan-continued-after-the-app-returned")
    XCTAssertTrue(app.photosAnalyzed("100", of: 100).waitForExistence(timeout: 30))
    screenshot("09-the-continued-scan-completes-the-library")
  }

  /// The Stand-ins hold the Scan before its first batch of 100, so a Scan
  /// that kept running in the background would have saved nothing; what the
  /// Scan analyzed before the app left the foreground survives only where
  /// the pause saved it. The next launch holds its Scan before it analyzes a
  /// Photo, so that Scan shows exactly what the store kept.
  @MainActor
  func testAScanPausedInTheBackgroundKeepsWhatItAnalyzedWhereIOSTerminatesTheApp() throws {
    let app = XCUIApplication.onStandIns(fixture: "large", holdingTheScanAfter: Self.heldAfter)
    app.launch()
    startAHeldScan(in: app)

    sendToTheBackground(app)
    // A short stay, as before iOS suspends an app: the simulator never
    // reports a suspended app.
    RunLoop.current.run(until: .now + 2)
    app.terminate()
    app.holdTheScan(after: 0)
    app.launchAgainOnItsStore()

    // The paused Scan lived in memory, so the app starts idle.
    let scan = app.buttons["Scan"]
    XCTAssertTrue(scan.waitForExistence(timeout: 10))
    XCTAssertTrue(app.staticTexts["No Clusters Yet"].exists)
    screenshot("10-the-app-launched-again-after-ios-terminated-it-in-the-background")
    scan.tap()
    let continued = app.progress(done: "[0-9]+", of: 100)
    XCTAssertTrue(continued.waitForExistence(timeout: 30))
    XCTAssertEqual(try XCTUnwrap(leadingNumber(of: continued.label)), Self.heldAfter)
    screenshot("11-the-next-scan-continues-from-what-the-paused-one-saved")
  }

  @MainActor
  func testAScanFindsCopiesOfAPhotoSavedFarApartInTimeAsADuplicateCluster() {
    let app = XCUIApplication.onStandIns(fixture: "copies-far-apart")
    app.launch()

    scanUntilItIsComplete(app, photos: 8)

    assertTheDuplicateClusterOfTheCopiesFarApart(in: app)
    screenshot("30-copies-far-apart-in-time-form-a-duplicate-cluster")

    // Copies far apart in time form no Similar Cluster.
    app.segmentedControls.buttons["Similar"].tap()

    XCTAssertTrue(app.staticTexts["No Similar Clusters"].waitForExistence(timeout: 10))
    XCTAssertFalse(app.clusters.firstMatch.exists)
    screenshot("37-the-filter-shows-no-similar-cluster-where-there-is-none")
  }

  @MainActor
  func testAtLaunchTheClustersOfTheLastScanShowWithoutAScan() {
    let app = XCUIApplication.onStandIns(fixture: "copies-far-apart")
    app.launch()
    scanUntilItIsComplete(app, photos: 8)
    app.terminate()

    app.launchAgainOnItsStore()

    assertTheDuplicateClusterOfTheCopiesFarApart(in: app)
    // No Scan has run since the launch.
    XCTAssertTrue(app.buttons["Scan"].exists)
    XCTAssertFalse(app.staticTexts["Scanning…"].exists)
    XCTAssertFalse(app.photosAnalyzed("[0-9]+", of: 8).exists)
    XCTAssertFalse(app.staticTexts["No Clusters Yet"].exists)
    screenshot("31-at-launch-the-clusters-of-the-last-scan-show-without-a-scan")
  }

  @MainActor
  func testAScanOfASeriesOfShotsShowsItAsASimilarClusterBesideADuplicateOne() {
    let app = XCUIApplication.onStandIns(fixture: "series")
    app.launch()

    scanUntilItIsComplete(app, photos: 12)

    // Newest first: the series, taken after the Photo whose copy was saved
    // a month later.
    XCTAssertTrue(app.clusters.firstMatch.waitForExistence(timeout: 10))
    XCTAssertEqual(app.clusters.count, 2)
    assertCluster(app.clusters.element(boundBy: 0), tier: "Similar", photos: 4)
    assertCluster(app.clusters.element(boundBy: 1), tier: "Duplicate", photos: 2)
    screenshot("32-a-series-of-shots-forms-a-similar-cluster")
  }

  @MainActor
  func testTheFilterByTierShowsTheClustersOfEachTierAlone() {
    let app = XCUIApplication.onStandIns(fixture: "series")
    app.launch()
    scanUntilItIsComplete(app, photos: 12)
    let tiers = app.segmentedControls.firstMatch
    XCTAssertTrue(tiers.waitForExistence(timeout: 10))
    XCTAssertTrue(tiers.buttons["All"].isSelected)
    XCTAssertEqual(app.clusters.count, 2)

    tiers.buttons["Duplicate"].tap()

    XCTAssertTrue(app.clusters.element(boundBy: 1).waitForNonExistence(timeout: 10))
    assertCluster(app.clusters.element(boundBy: 0), tier: "Duplicate", photos: 2)
    screenshot("33-the-filter-shows-the-duplicate-clusters-alone")

    tiers.buttons["Similar"].tap()

    XCTAssertTrue(app.clusters.firstMatch.staticTexts["Similar"].waitForExistence(timeout: 10))
    XCTAssertEqual(app.clusters.count, 1)
    assertCluster(app.clusters.element(boundBy: 0), tier: "Similar", photos: 4)
    screenshot("34-the-filter-shows-the-similar-clusters-alone")

    tiers.buttons["All"].tap()

    XCTAssertTrue(app.clusters.element(boundBy: 1).waitForExistence(timeout: 10))
    XCTAssertEqual(app.clusters.count, 2)
  }

  @MainActor
  func testAScanLeavesTheScreenshotsOutOfEveryCluster() {
    let app = XCUIApplication.onStandIns(fixture: "screenshots")
    app.launch()

    scanUntilItIsComplete(app, photos: 8)

    // The second Photo and its copy, without the screenshot of it; and no
    // Cluster of the two screenshots of one screen.
    XCTAssertTrue(app.clusters.firstMatch.waitForExistence(timeout: 10))
    XCTAssertEqual(app.clusters.count, 1)
    assertCluster(app.clusters.element(boundBy: 0), tier: "Duplicate", photos: 2)
    screenshot("35-screenshots-take-no-part-in-any-cluster")
  }

  /// The Stand-ins hold the Scan of the series Fixture once it is done with
  /// its first seven Photos, which hold the shots of the series and not the
  /// copy of the first Photo.
  @MainActor
  func testACancelledScanShowsTheClustersOfThePhotosItAnalyzedMarkedAsPartial() {
    let app = XCUIApplication.onStandIns(fixture: "series", holdingTheScanAfter: 7)
    app.launch()
    let scan = app.buttons["Scan"]
    XCTAssertTrue(scan.waitForExistence(timeout: 10))
    scan.tap()
    XCTAssertTrue(app.progress(done: "7", of: 12).waitForExistence(timeout: 30))

    app.buttons["Cancel"].tap()

    XCTAssertTrue(app.staticTexts["Scan Cancelled"].waitForExistence(timeout: 10))
    XCTAssertTrue(app.photosAnalyzed("7", of: 12).exists)
    XCTAssertTrue(app.staticTexts["Partial: 7 of 12 Photos analyzed"].waitForExistence(timeout: 10))
    XCTAssertEqual(app.clusters.count, 1)
    assertCluster(app.clusters.element(boundBy: 0), tier: "Similar", photos: 4)
    screenshot("36-a-cancelled-scan-shows-its-clusters-marked-as-partial")

    // The hold ended with the cancel, so this Scan runs at the Fixture's pace.
    scanUntilItIsComplete(app, photos: 12)

    XCTAssertTrue(app.clusters.element(boundBy: 1).waitForExistence(timeout: 10))
    XCTAssertFalse(app.staticText(matching: "Partial: .*").exists)
  }

  /// Taps Scan, and waits until the Scan of the Fixture of that many Photos,
  /// each of which it can analyze, is complete.
  @MainActor
  private func scanUntilItIsComplete(_ app: XCUIApplication, photos: Int) {
    let scan = app.buttons["Scan"]
    XCTAssertTrue(scan.waitForExistence(timeout: 10))
    scan.tap()
    XCTAssertTrue(app.photosAnalyzed("\(photos)", of: photos).waitForExistence(timeout: 30))
  }

  /// Asserts that the screen lists one Cluster: the Duplicate of the second
  /// Photo of the copies-far-apart Fixture and its two copies, saved again
  /// three months and a year later.
  @MainActor
  private func assertTheDuplicateClusterOfTheCopiesFarApart(in app: XCUIApplication) {
    let cluster = app.clusters.firstMatch
    XCTAssertTrue(cluster.waitForExistence(timeout: 10))
    XCTAssertEqual(app.clusters.count, 1)
    assertCluster(cluster, tier: "Duplicate", photos: 3)
  }

  /// Asserts that the Cluster in the list shows its tier, its number of
  /// Photos, as many thumbnails, and its largest Distance, such as
  /// "Largest Distance 0.21".
  @MainActor
  private func assertCluster(
    _ cluster: XCUIElement, tier: String, photos: Int, file: StaticString = #filePath,
    line: UInt = #line
  ) {
    XCTAssertTrue(cluster.staticTexts[tier].exists, "no tier \(tier)", file: file, line: line)
    XCTAssertTrue(cluster.staticTexts["\(photos) Photos"].exists, file: file, line: line)
    XCTAssertTrue(
      cluster.staticTexts.matching(
        NSPredicate(format: "label MATCHES %@", "Largest Distance [0-9]+[.,][0-9]{2}")
      ).firstMatch.exists, "no largest Distance", file: file, line: line)
    let thumbnails = cluster.images.matching(identifier: "Thumbnail")
    XCTAssertTrue(
      thumbnails.element(boundBy: photos - 1).waitForExistence(timeout: 10), file: file,
      line: line)
    XCTAssertEqual(thumbnails.count, photos, file: file, line: line)
  }

  /// Taps Scan on the large Fixture, and waits until the Scan, which the
  /// Stand-ins hold, is done with the first `heldAfter` Photos.
  @MainActor
  private func startAHeldScan(in app: XCUIApplication) {
    let scan = app.buttons["Scan"]
    XCTAssertTrue(scan.waitForExistence(timeout: 10))
    scan.tap()
    XCTAssertTrue(app.progress(done: "\(Self.heldAfter)", of: 100).waitForExistence(timeout: 30))
  }

  /// Goes to the Home Screen, as the User does to leave the app, and waits
  /// until the app has left the foreground.
  @MainActor
  private func sendToTheBackground(_ app: XCUIApplication) {
    XCUIDevice.shared.press(.home)
    let left = expectation(
      for: NSPredicate(format: "state != %d", XCUIApplication.State.runningForeground.rawValue),
      evaluatedWith: app)
    wait(for: [left], timeout: 10)
  }

  /// The number a label starts with, such as 42 of "42 of 100".
  private func leadingNumber(of label: String) -> Int? {
    Int(label.prefix { $0.isNumber })
  }
}

extension XCUIApplication {
  /// The Clusters the screen lists, in their order.
  @MainActor
  fileprivate var clusters: XCUIElementQuery {
    descendants(matching: .any).matching(identifier: "Cluster")
  }

  /// The running Scan's progress, "n of m", where n counts the Photos it is
  /// done with, analyzed or not, and `done` is a regular expression that
  /// matches n.
  @MainActor
  fileprivate func progress(done: String, of photos: Int) -> XCUIElement {
    staticText(matching: "\(done) of \(photos)")
  }

  /// The count of a Scan that is not running, "n of m Photos analyzed",
  /// where `analyzed` is a regular expression that matches n.
  @MainActor
  fileprivate func photosAnalyzed(_ analyzed: String, of photos: Int) -> XCUIElement {
    staticText(matching: "\(analyzed) of \(photos) Photos analyzed")
  }

  /// How many Photos a Scan that is not running could not analyze, such as
  /// "2 Photos could not be analyzed", where `photos` is a regular expression
  /// that matches "2 Photos".
  @MainActor
  fileprivate func notAnalyzed(matching photos: String) -> XCUIElement {
    staticText(matching: "\(photos) could not be analyzed")
  }

  /// How many Photos a Scan that is not running fetched from iCloud, such as
  /// "2 Photos fetched from iCloud", where `photos` is a regular expression
  /// that matches "2 Photos".
  @MainActor
  fileprivate func fetchedFromICloud(matching photos: String) -> XCUIElement {
    staticText(matching: "\(photos) fetched from iCloud")
  }

  /// What the screen shows at one instant: the labels of its texts and
  /// buttons, and the value of its bar, if it has one. Two queries of the
  /// screen can each find a later state of a running Scan; this one
  /// snapshot cannot.
  @MainActor
  fileprivate func atOneInstant() throws -> (labels: [String], bar: String?) {
    func withDescendants(_ element: any XCUIElementSnapshot) -> [any XCUIElementSnapshot] {
      [element] + element.children.flatMap(withDescendants)
    }
    let elements = withDescendants(try snapshot())
    return (
      elements.filter { [.staticText, .button].contains($0.elementType) }.map(\.label),
      elements.first { $0.elementType == .progressIndicator }?.value as? String
    )
  }

  /// The first text whose whole label the regular expression matches.
  @MainActor
  fileprivate func staticText(matching pattern: String) -> XCUIElement {
    staticTexts.matching(NSPredicate(format: "label MATCHES %@", pattern)).firstMatch
  }
}
