import XCTest

final class PhotoGroupsScreenTests: XCTestCase {
  /// How many Photos of the large Fixture its Scan is done with where the
  /// Stand-ins hold it (`holdTheScan(after:)`): it stays running at "20 of
  /// 100 photos checked", however slow the runner, until the test cancels it
  /// or sends the app to the background.
  private static let heldAfter = 20

  override func setUp() {
    continueAfterFailure = false
  }

  /// The small Fixture's Scan takes about three seconds, which the queries of
  /// a slow runner can miss, so the Stand-ins hold it once it is done with
  /// half of the Fixture's twelve Photos. The hold ends as the app leaves the
  /// foreground, and the Scan, paused there, continues at the Fixture's pace
  /// once the app returns.
  @MainActor
  func testAScanOfTheSmallFixtureShowsItsProgressAndThenHowManyPhotosItChecked() {
    let app = XCUIApplication.onStandIns(fixture: "small", holdingTheScanAfter: 6)
    app.launch()

    XCTAssertTrue(app.navigationBars["Similar Photos"].waitForExistence(timeout: 10))
    XCTAssertTrue(app.staticTexts["No Similar Photos Yet"].exists)
    XCTAssertTrue(app.findSimilarPhotos.exists)
    screenshot("01-before-the-first-scan")

    app.findSimilarPhotos.tap()
    XCTAssertTrue(app.photosChecked("6", of: 12).waitForExistence(timeout: 30))
    XCTAssertTrue(app.lookingThroughThePhotos.exists)
    XCTAssertFalse(app.findSimilarPhotos.exists)
    screenshot("02-a-scan-in-progress")

    sendToTheBackground(app)
    app.activate()

    app.assertTheScanEnds(checking: 12, of: 12)
    XCTAssertFalse(app.lookingThroughThePhotos.exists)
    // Every Photo of the small Fixture can be analyzed.
    XCTAssertFalse(app.notChecked(matching: "[0-9]+ photos?").exists)
    screenshot("03-after-the-scan")
  }

  /// A library of a person's size, whose counts group their digits as the
  /// locale does: the test launches the app in that of the United States, as
  /// the simulator's own may write "3.000 of 8.000". The Stand-ins hold the
  /// Scan there.
  @MainActor
  func testARunningScanOfThousandsShowsHowManyPhotosAreCheckedOfHowMany() {
    let app = XCUIApplication.onStandIns(fixture: "thousands", holdingTheScanAfter: 3_000)
    app.launchArguments += ["-AppleLocale", "en_US"]
    app.launch()
    XCTAssertTrue(app.findSimilarPhotos.waitForExistence(timeout: 10))

    app.findSimilarPhotos.tap()

    XCTAssertTrue(
      app.staticTexts["3,000 of 8,000 photos checked"].waitForExistence(timeout: 90))
    XCTAssertTrue(app.lookingThroughThePhotos.exists)
    XCTAssertFalse(app.notChecked(matching: ".*").exists)
    screenshot("91-a-running-scan-of-thousands-of-photos")
  }

  /// Of the failing-and-icloud Fixture, two Photos come from iCloud, and the
  /// screen says nothing of it: they are checked as the others are.
  @MainActor
  func testACompleteScanShowsHowManyPhotosCouldNotBeChecked() {
    let app = XCUIApplication.onStandIns(fixture: "failing-and-icloud")
    app.launch()
    XCTAssertTrue(app.findSimilarPhotos.waitForExistence(timeout: 10))

    app.findSimilarPhotos.tap()

    app.assertTheScanEnds(checking: 10, of: 12)
    XCTAssertTrue(app.notChecked(matching: "2 photos").exists)
    XCTAssertFalse(app.staticText(matching: ".*iCloud.*").exists)
    screenshot("12-a-complete-scan-with-photos-that-could-not-be-checked")

    // The next Scan tries the two that failed again: held before it looks at
    // a Photo, it counts neither as one that could not be checked.
    app.terminate()
    app.holdTheScan(after: 0)
    app.launchAgainOnItsStore()
    XCTAssertTrue(app.findSimilarPhotos.waitForExistence(timeout: 10))
    app.findSimilarPhotos.tap()
    XCTAssertTrue(app.photosChecked("10", of: 12).waitForExistence(timeout: 30))
    XCTAssertTrue(app.lookingThroughThePhotos.exists)
    XCTAssertFalse(app.notChecked(matching: ".*").exists)
    screenshot("13-the-next-scan-tries-the-photos-that-could-not-be-checked-again")
  }

  /// The Stand-ins hold the Scan once it is done with the Fixture's first
  /// four Photos, of which it could not analyze two: its texts say "2 of 12
  /// photos checked" and "2 photos could not be checked", and its bar counts
  /// both.
  @MainActor
  func testARunningScanShowsWhatCouldNotBeCheckedAndItsTextsCountWhatItsBarCounts() throws {
    let app = XCUIApplication.onStandIns(fixture: "failing-and-icloud", holdingTheScanAfter: 4)
    app.launch()
    XCTAssertTrue(app.findSimilarPhotos.waitForExistence(timeout: 10))

    app.findSimilarPhotos.tap()

    XCTAssertTrue(app.photosChecked("2", of: 12).waitForExistence(timeout: 30))
    XCTAssertTrue(app.notChecked(matching: "2 photos").waitForExistence(timeout: 30))
    XCTAssertTrue(app.lookingThroughThePhotos.exists)
    XCTAssertTrue(app.buttons["Cancel"].exists)
    // The bar's value is a percentage, "33%" or "33 %" by the locale.
    let bar = try XCTUnwrap(app.progressIndicators.firstMatch.value as? String)
    XCTAssertEqual(Double(try XCTUnwrap(leadingNumber(of: bar))), 4 / 12 * 100, accuracy: 1)
    screenshot("14-a-running-scan-shows-how-many-photos-could-not-be-checked")

    app.buttons["Cancel"].tap()

    XCTAssertTrue(app.staticTexts["Cancelled"].waitForExistence(timeout: 10))
    XCTAssertTrue(app.photosChecked("2", of: 12).exists)
    XCTAssertTrue(app.notChecked(matching: "2 photos").exists)
  }

  @MainActor
  func testACancelledScanShowsItsPartialCountAndTheNextScanCompletesIt() throws {
    let app = XCUIApplication.onStandIns(fixture: "large", holdingTheScanAfter: Self.heldAfter)
    app.launch()
    startAHeldScan(in: app)
    let cancel = app.buttons["Cancel"]
    XCTAssertTrue(cancel.exists)
    screenshot("05-a-running-scan-with-its-cancel-button")
    cancel.tap()

    XCTAssertTrue(app.staticTexts["Cancelled"].waitForExistence(timeout: 10))
    XCTAssertTrue(app.photosChecked("\(Self.heldAfter)", of: 100).exists)
    XCTAssertFalse(cancel.exists)
    XCTAssertTrue(app.findSimilarPhotos.exists)
    screenshot("06-a-cancelled-scan-with-its-partial-count")

    // The hold ended with the cancel, so this Scan runs at the Fixture's pace.
    app.findSimilarPhotos.tap()
    XCTAssertTrue(app.lookingThroughThePhotos.waitForExistence(timeout: 10))
    XCTAssertGreaterThanOrEqual(try photosChecked(in: app), Self.heldAfter)
    app.assertTheScanEnds(checking: 100, of: 100)
    XCTAssertFalse(app.staticTexts["Cancelled"].exists)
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
    XCTAssertTrue(app.lookingThroughThePhotos.waitForExistence(timeout: 10))
    XCTAssertGreaterThanOrEqual(try photosChecked(in: app), Self.heldAfter)
    XCTAssertTrue(app.buttons["Cancel"].exists)
    screenshot("08-a-scan-continued-after-the-app-returned")
    app.assertTheScanEnds(checking: 100, of: 100)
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
    XCTAssertTrue(app.findSimilarPhotos.waitForExistence(timeout: 10))
    XCTAssertTrue(app.staticTexts["No Similar Photos Yet"].exists)
    screenshot("10-the-app-launched-again-after-ios-terminated-it-in-the-background")
    app.findSimilarPhotos.tap()
    XCTAssertTrue(app.photosChecked("[0-9]+", of: 100).waitForExistence(timeout: 30))
    XCTAssertEqual(try photosChecked(in: app), Self.heldAfter)
    screenshot("11-the-next-scan-continues-from-what-the-paused-one-saved")
  }

  @MainActor
  func testAScanFindsCopiesOfAPhotoSavedFarApartInTimeAsADuplicatePhotoGroup() {
    let app = XCUIApplication.onStandIns(fixture: "copies-far-apart")
    app.launch()

    app.scanUntilItIsComplete(photos: 8)

    assertTheDuplicatePhotoGroupOfTheCopiesFarApart(in: app)
    screenshot("30-copies-far-apart-in-time-form-a-duplicate-photo-group")

    // Copies far apart in time form no Similar Photo Group.
    app.segmentedControls.buttons["Similar"].tap()

    XCTAssertTrue(app.staticTexts["No Similar Photos"].waitForExistence(timeout: 10))
    XCTAssertFalse(app.photoGroups.firstMatch.exists)
    screenshot("37-the-filter-shows-no-similar-photo-group-where-there-is-none")
  }

  @MainActor
  func testAtLaunchThePhotoGroupsOfTheLastScanShowWithoutAScan() {
    let app = XCUIApplication.onStandIns(fixture: "copies-far-apart")
    app.launch()
    app.scanUntilItIsComplete(photos: 8)
    app.terminate()

    app.launchAgainOnItsStore()

    assertTheDuplicatePhotoGroupOfTheCopiesFarApart(in: app)
    app.assertNoScanRanSinceTheLaunch(of: 8)
    XCTAssertFalse(app.staticTexts["No Similar Photos Yet"].exists)
    screenshot("31-at-launch-the-photo-groups-of-the-last-scan-show-without-a-scan")
  }

  @MainActor
  func testAScanOfASeriesOfShotsShowsItAsASimilarPhotoGroupBesideADuplicateOne() {
    let app = XCUIApplication.onStandIns(fixture: "series")
    app.launch()

    app.scanUntilItIsComplete(photos: 12)

    // Newest first: the series, taken after the Photo whose copy was saved
    // a month later.
    XCTAssertTrue(app.photoGroups.firstMatch.waitForExistence(timeout: 10))
    XCTAssertEqual(app.photoGroups.count, 2)
    assertPhotoGroup(app.photoGroups.element(boundBy: 0), tier: "Similar", photos: 4)
    assertPhotoGroup(app.photoGroups.element(boundBy: 1), tier: "Duplicate", photos: 2)
    screenshot("32-a-series-of-shots-forms-a-similar-photo-group")
  }

  @MainActor
  func testTheFilterByTierShowsThePhotoGroupsOfEachTierAlone() {
    let app = XCUIApplication.onStandIns(fixture: "series")
    app.launch()
    app.scanUntilItIsComplete(photos: 12)
    let tiers = app.segmentedControls.firstMatch
    XCTAssertTrue(tiers.waitForExistence(timeout: 10))
    XCTAssertTrue(tiers.buttons["All"].isSelected)
    XCTAssertEqual(app.photoGroups.count, 2)

    tiers.buttons["Duplicate"].tap()

    XCTAssertTrue(app.photoGroups.element(boundBy: 1).waitForNonExistence(timeout: 10))
    assertPhotoGroup(app.photoGroups.element(boundBy: 0), tier: "Duplicate", photos: 2)
    screenshot("33-the-filter-shows-the-duplicate-photo-groups-alone")

    tiers.buttons["Similar"].tap()

    XCTAssertTrue(app.photoGroups.firstMatch.staticTexts["Similar"].waitForExistence(timeout: 10))
    XCTAssertEqual(app.photoGroups.count, 1)
    assertPhotoGroup(app.photoGroups.element(boundBy: 0), tier: "Similar", photos: 4)
    screenshot("34-the-filter-shows-the-similar-photo-groups-alone")

    tiers.buttons["All"].tap()

    XCTAssertTrue(app.photoGroups.element(boundBy: 1).waitForExistence(timeout: 10))
    XCTAssertEqual(app.photoGroups.count, 2)
  }

  @MainActor
  func testAScanLeavesTheScreenshotsOutOfEveryPhotoGroup() {
    let app = XCUIApplication.onStandIns(fixture: "screenshots")
    app.launch()

    app.scanUntilItIsComplete(photos: 8)

    // The second Photo and its copy, without the screenshot of it; and no
    // Photo Group of the two screenshots of one screen.
    XCTAssertTrue(app.photoGroups.firstMatch.waitForExistence(timeout: 10))
    XCTAssertEqual(app.photoGroups.count, 1)
    assertPhotoGroup(app.photoGroups.element(boundBy: 0), tier: "Duplicate", photos: 2)
    screenshot("35-screenshots-take-no-part-in-any-photo-group")
  }

  /// The Photo Groups of the favorites-and-edited Fixture, newest first: its
  /// series of three shots, whose Keeper is the last of them, edited; its
  /// second Photo with two copies of it, whose Keeper is the last of them, a
  /// favorite; and its first Photo with two copies of it, both favorites,
  /// which are its two Keepers (spec 0001, user stories 30 and 43).
  @MainActor
  func testEachPhotoGroupInTheListShowsItsKeepersFirstAmongItsThumbnails() {
    let app = XCUIApplication.onStandIns(fixture: "favorites-and-edited")
    app.launch()

    app.scanUntilItIsComplete(photos: 13)

    XCTAssertTrue(app.photoGroups.element(boundBy: 2).waitForExistence(timeout: 10))
    XCTAssertEqual(app.photoGroups.count, 3)
    for (index, (tier, keepers)) in [("Similar", 1), ("Duplicate", 1), ("Duplicate", 2)]
      .enumerated()
    {
      let photoGroup = app.photoGroups.element(boundBy: index)
      assertPhotoGroup(photoGroup, tier: tier, photos: 3)
      XCTAssertEqual(photoGroup.keeperBadges.count, keepers, "Keepers of Photo Group \(index + 1)")
      for keeper in 0..<keepers {
        let badge = photoGroup.keeperBadges.element(boundBy: keeper).frame
        XCTAssertTrue(
          photoGroup.thumbnails.element(boundBy: keeper).frame.contains(
            CGPoint(x: badge.midX, y: badge.midY)),
          "Keeper \(keeper + 1) of Photo Group \(index + 1) is not on its thumbnail \(keeper + 1)")
      }
    }
    screenshot("38-the-photo-groups-list-shows-each-photo-groups-keepers-first")
  }

  /// The Stand-ins hold the Scan of the series Fixture once it is done with
  /// its first seven Photos, which hold the shots of the series and not the
  /// copy of the first Photo.
  @MainActor
  func testACancelledScanShowsThePhotoGroupsOfThePhotosItAnalyzedMarkedAsPartial() {
    let app = XCUIApplication.onStandIns(fixture: "series", holdingTheScanAfter: 7)
    app.launch()
    XCTAssertTrue(app.findSimilarPhotos.waitForExistence(timeout: 10))
    app.findSimilarPhotos.tap()
    XCTAssertTrue(app.photosChecked("7", of: 12).waitForExistence(timeout: 30))

    app.buttons["Cancel"].tap()

    XCTAssertTrue(app.staticTexts["Cancelled"].waitForExistence(timeout: 10))
    XCTAssertTrue(app.photosChecked("7", of: 12).exists)
    XCTAssertTrue(app.staticTexts["Partial: 7 of 12 photos checked"].waitForExistence(timeout: 10))
    XCTAssertEqual(app.photoGroups.count, 1)
    assertPhotoGroup(app.photoGroups.element(boundBy: 0), tier: "Similar", photos: 4)
    screenshot("36-a-cancelled-scan-shows-its-photo-groups-marked-as-partial")

    // The hold ended with the cancel, so this Scan runs at the Fixture's pace.
    app.scanUntilItIsComplete(photos: 12)

    XCTAssertTrue(app.photoGroups.element(boundBy: 1).waitForExistence(timeout: 10))
    XCTAssertFalse(app.staticText(matching: "Partial: .*").exists)
  }

  /// Asserts that the screen lists one Photo Group: the Duplicate of the
  /// second Photo of the copies-far-apart Fixture and its two copies, saved
  /// again three months and a year later.
  @MainActor
  private func assertTheDuplicatePhotoGroupOfTheCopiesFarApart(in app: XCUIApplication) {
    let photoGroup = app.photoGroups.firstMatch
    XCTAssertTrue(photoGroup.waitForExistence(timeout: 10))
    XCTAssertEqual(app.photoGroups.count, 1)
    assertPhotoGroup(photoGroup, tier: "Duplicate", photos: 3)
  }

  /// Taps Find Similar Photos on the large Fixture, and waits until the Scan,
  /// which the Stand-ins hold, is done with the first `heldAfter` Photos.
  @MainActor
  private func startAHeldScan(in app: XCUIApplication) {
    XCTAssertTrue(app.findSimilarPhotos.waitForExistence(timeout: 10))
    app.findSimilarPhotos.tap()
    XCTAssertTrue(app.photosChecked("\(Self.heldAfter)", of: 100).waitForExistence(timeout: 30))
  }

  /// How many Photos of the large Fixture its Scan says it checked so far.
  @MainActor
  private func photosChecked(in app: XCUIApplication) throws -> Int {
    try XCTUnwrap(leadingNumber(of: app.photosChecked("[0-9]+", of: 100).label))
  }

  /// The number a label starts with, such as 42 of "42 of 100 photos
  /// checked".
  private func leadingNumber(of label: String) -> Int? {
    Int(label.prefix { $0.isNumber })
  }
}
