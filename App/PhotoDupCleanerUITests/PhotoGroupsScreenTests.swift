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
  func testAScanOfTheSmallFixtureShowsItsProgressAndThenHowManyPhotosItAnalyzed() {
    let app = XCUIApplication.onStandIns(fixture: "small", holdingTheScanAfter: 6)
    app.launch()

    XCTAssertTrue(app.navigationBars["Similar Photos"].waitForExistence(timeout: 10))
    // Once the app has checked the library, which holds no Photo Group yet.
    XCTAssertTrue(app.noSimilarPhotosYet.waitForExistence(timeout: 10))
    XCTAssertTrue(
      app.staticTexts[
        "Photo Cleaner looks through your library for photos that show the same thing, and suggests which of them to keep."
      ].exists)
    XCTAssertTrue(app.findSimilarPhotos.exists)
    XCTAssertFalse(app.checkingForChanges.exists)
    XCTAssertFalse(app.noSimilarPhotosFound.exists)
    screenshot("01-before-the-first-scan")

    app.startAScan()
    XCTAssertTrue(app.photosChecked("6", of: 12).waitForExistence(timeout: 30))
    XCTAssertTrue(app.lookingThroughThePhotos.exists)
    XCTAssertFalse(app.findSimilarPhotos.exists)
    screenshot("02-a-scan-in-progress")

    sendToTheBackground(app)
    app.activate()

    app.assertTheScanEnds(analyzing: 12, of: 12)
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

    app.startAScan()

    XCTAssertTrue(
      app.staticTexts["3,000 of 8,000 photos checked"].waitForExistence(timeout: 90))
    XCTAssertTrue(app.lookingThroughThePhotos.exists)
    XCTAssertFalse(app.notChecked(matching: ".*").exists)
    screenshot("91-a-running-scan-of-thousands-of-photos")
  }

  /// Of the failing-and-icloud Fixture, two Photos come from iCloud, and the
  /// screen says nothing of it: they count as the others do.
  @MainActor
  func testACompleteScanShowsHowManyPhotosCouldNotBeChecked() {
    let app = XCUIApplication.onStandIns(fixture: "failing-and-icloud")
    app.launch()

    app.startAScan()

    app.assertTheScanEnds(analyzing: 10, of: 12)
    XCTAssertTrue(app.notChecked(matching: "2 photos").exists)
    XCTAssertFalse(app.staticText(matching: ".*iCloud.*").exists)
    screenshot("12-a-complete-scan-with-photos-that-could-not-be-checked")

    // The Check at the next launch leaves the two that failed to the next
    // Scan (spec 0001, story 17): the Stand-ins hold every Photo's thumbnail,
    // so a Check that asked for one would keep checking for changes. The next
    // Scan tries them again: held before it looks at a Photo, it counts
    // neither as one that could not be checked.
    app.terminate()
    app.holdTheScan(after: 0)
    app.launchAgainOnItsStore()
    app.assertNoScanRanSinceTheLaunch(of: 12)
    app.startAScan()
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

    app.startAScan()

    XCTAssertTrue(app.photosChecked("2", of: 12).waitForExistence(timeout: 30))
    XCTAssertTrue(app.notChecked(matching: "2 photos").waitForExistence(timeout: 30))
    XCTAssertTrue(app.lookingThroughThePhotos.exists)
    XCTAssertTrue(app.buttons["Cancel"].exists)
    // The bar's value is a percentage, "33%" or "33 %" by the locale.
    let bar = try XCTUnwrap(app.progressIndicators.firstMatch.value as? String)
    XCTAssertEqual(Double(try XCTUnwrap(leadingNumber(of: bar))), 4 / 12 * 100, accuracy: 1)
    screenshot("14-a-running-scan-shows-how-many-photos-could-not-be-checked")

    app.buttons["Cancel"].tap()

    XCTAssertTrue(app.cancelled.waitForExistence(timeout: 10))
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

    XCTAssertTrue(app.cancelled.waitForExistence(timeout: 10))
    XCTAssertTrue(app.photosChecked("\(Self.heldAfter)", of: 100).exists)
    XCTAssertFalse(cancel.exists)
    XCTAssertTrue(app.findSimilarPhotos.exists)
    screenshot("06-a-cancelled-scan-with-its-partial-count")

    // The hold ended with the cancel, so this Scan runs at the Fixture's pace.
    app.startAScan()
    XCTAssertTrue(app.lookingThroughThePhotos.waitForExistence(timeout: 10))
    XCTAssertGreaterThanOrEqual(try photosChecked(in: app), Self.heldAfter)
    app.assertTheScanEnds(analyzing: 100, of: 100)
    XCTAssertFalse(app.cancelled.exists)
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
    app.assertTheScanEnds(analyzing: 100, of: 100)
    screenshot("09-the-continued-scan-completes-the-library")
  }

  /// The Stand-ins hold the Scan before its first batch of 100, so a Scan
  /// that kept running in the background would have saved nothing; what the
  /// Scan analyzed before the app left the foreground survives only where
  /// the pause saved it. The next launch holds its Scan before it analyzes a
  /// Photo, so that the Scan it resumes shows exactly what the store kept.
  @MainActor
  func testAScanPausedInTheBackgroundResumesAtTheNextLaunchWhereIOSTerminatedTheApp() throws {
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

    // The store kept the Scan unfinished, so the launch resumes it, from
    // what the pause saved, without the User's tap.
    XCTAssertTrue(app.lookingThroughThePhotos.waitForExistence(timeout: 10))
    XCTAssertEqual(try photosChecked(in: app), Self.heldAfter)
    XCTAssertTrue(app.buttons["Cancel"].exists)
    XCTAssertFalse(app.findSimilarPhotos.exists)
    XCTAssertFalse(app.noSimilarPhotosYet.exists)
    screenshot("10-a-scan-paused-in-the-background-resumes-at-the-next-launch")
  }

  /// The copies of the copies-far-apart Fixture were saved three months and
  /// a year after the Photo they copy, far beyond the time window.
  @MainActor
  func testAScanFindsCopiesOfAPhotoSavedFarApartInTimeAsOnePhotoGroup() {
    let app = XCUIApplication.onStandIns(fixture: "copies-far-apart")
    app.launch()

    app.scanUntilItIsComplete(photos: 8)

    assertThePhotoGroupOfTheCopiesFarApart(in: app)
    // Neither a tier nor a filter by tier.
    XCTAssertFalse(app.segmentedControls.firstMatch.exists)
    XCTAssertFalse(app.staticTexts["Duplicate"].exists)
    screenshot("30-copies-far-apart-in-time-form-one-photo-group")
  }

  @MainActor
  func testAtLaunchThePhotoGroupsOfTheLastScanShowWithoutAScan() {
    let app = XCUIApplication.onStandIns(fixture: "copies-far-apart")
    app.launch()
    app.scanUntilItIsComplete(photos: 8)
    app.terminate()

    app.launchAgainOnItsStore()

    assertThePhotoGroupOfTheCopiesFarApart(in: app)
    app.assertNoScanRanSinceTheLaunch(of: 8)
    XCTAssertFalse(app.noSimilarPhotosYet.exists)
    screenshot("31-at-launch-the-photo-groups-of-the-last-scan-show-without-a-scan")
  }

  /// The series Fixture's Photo Groups, newest first by their newest Photo:
  /// its first Photo with its copy saved a month later, and its series of
  /// four shots, taken that day.
  @MainActor
  func testAScanOfASeriesOfShotsAndACopyListsTheirPhotoGroupsNewestFirst() {
    let app = XCUIApplication.onStandIns(fixture: "series")
    app.launch()

    app.scanUntilItIsComplete(photos: 12)

    XCTAssertTrue(app.photoGroups.firstMatch.waitForExistence(timeout: 10))
    XCTAssertEqual(app.photoGroups.count, 2)
    assertPhotoGroup(app.photoGroups.element(boundBy: 0), photos: 2)
    assertPhotoGroup(app.photoGroups.element(boundBy: 1), photos: 4)
    screenshot("32-the-photo-groups-are-listed-newest-first-by-their-newest-photo")
  }

  /// The series-with-a-chain Fixture's five shots drift from one scene to
  /// another, each close to the one before: the first three are each similar
  /// to every other, and so are the last two, but the fourth is not similar
  /// to the first two. Its Photo Groups, newest first: the last two shots,
  /// and the first three.
  @MainActor
  func testAScanSplitsASeriesWhoseShotsDriftFromOneSceneToAnotherIntoPhotoGroupsOfSimilarShots() {
    let app = XCUIApplication.onStandIns(fixture: "series-with-a-chain")
    app.launch()

    app.scanUntilItIsComplete(photos: 8)

    XCTAssertTrue(app.photoGroups.firstMatch.waitForExistence(timeout: 10))
    XCTAssertEqual(app.photoGroups.count, 2)
    assertPhotoGroup(app.photoGroups.element(boundBy: 0), photos: 2)
    assertPhotoGroup(app.photoGroups.element(boundBy: 1), photos: 3)
    screenshot("34-a-series-whose-shots-drift-splits-into-photo-groups-of-similar-shots")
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
    assertPhotoGroup(app.photoGroups.element(boundBy: 0), photos: 2)
    screenshot("35-screenshots-take-no-part-in-any-photo-group")
  }

  /// The Photo Groups of the favorites-and-edited Fixture, newest first: its
  /// second Photo with two copies of it, whose Keeper is the last of them, a
  /// favorite saved again a month after it; its first Photo with two copies
  /// of it, both favorites, which are its two Keepers, the newer saved again
  /// two days after it; and its series of three shots, whose Keeper is the
  /// last of them, edited (spec 0001, user stories 30 and 43). Each row
  /// shows the day its newest Photo was taken, its number of Photos, and its
  /// thumbnails, its Keepers first, each marked Keep.
  @MainActor
  func
    testEachPhotoGroupInTheListShowsItsDateItsNumberOfPhotosAndItsThumbnailsWithItsKeepersMarked()
  {
    let app = XCUIApplication.onStandIns(fixture: "favorites-and-edited")
    app.launch()

    app.scanUntilItIsComplete(photos: 13)

    XCTAssertTrue(app.photoGroups.element(boundBy: 2).waitForExistence(timeout: 10))
    XCTAssertEqual(app.photoGroups.count, 3)
    // The newest Photo of each: 1 July 2026 at 11:00 UTC, 3 June at 10:00,
    // and 1 June at 13:11.
    let newest = [1_782_903_600, 1_780_480_800, 1_780_319_460].map(
      Date.init(timeIntervalSince1970:))
    for (index, keepers) in [1, 2, 1].enumerated() {
      let photoGroup = app.photoGroups.element(boundBy: index)
      assertPhotoGroup(photoGroup, photos: 3, newest: newest[index])
      XCTAssertEqual(photoGroup.keepMarks.count, keepers, "Keepers of Photo Group \(index + 1)")
      for keeper in 0..<keepers {
        let mark = photoGroup.keepMarks.element(boundBy: keeper).frame
        XCTAssertTrue(
          photoGroup.thumbnails.element(boundBy: keeper).frame.contains(
            CGPoint(x: mark.midX, y: mark.midY)),
          "Keeper \(keeper + 1) of Photo Group \(index + 1) is not on its thumbnail \(keeper + 1)")
      }
    }
    screenshot(
      "38-the-list-shows-each-photo-groups-date-number-of-photos-and-thumbnails-keepers-marked-keep"
    )
  }

  /// The Stand-ins hold the Scan of the series Fixture once it is done with
  /// its first seven Photos, which hold the shots of the series and not the
  /// copy of the first Photo.
  @MainActor
  func testACancelledScanShowsThePhotoGroupsOfThePhotosItAnalyzedMarkedAsPartial() {
    let app = XCUIApplication.onStandIns(fixture: "series", holdingTheScanAfter: 7)
    app.launch()
    app.startAScan()
    XCTAssertTrue(app.photosChecked("7", of: 12).waitForExistence(timeout: 30))

    app.buttons["Cancel"].tap()

    XCTAssertTrue(app.cancelled.waitForExistence(timeout: 10))
    XCTAssertTrue(app.photosChecked("7", of: 12).exists)
    XCTAssertTrue(app.staticTexts["Partial: 7 of 12 photos checked"].waitForExistence(timeout: 10))
    XCTAssertEqual(app.photoGroups.count, 1)
    assertPhotoGroup(app.photoGroups.element(boundBy: 0), photos: 4)
    screenshot("36-a-cancelled-scan-shows-its-photo-groups-marked-as-partial")

    // The hold ended with the cancel, so this Scan runs at the Fixture's pace.
    app.scanUntilItIsComplete(photos: 12)

    XCTAssertTrue(app.photoGroups.element(boundBy: 1).waitForExistence(timeout: 10))
    XCTAssertFalse(app.staticText(matching: "Partial: .*").exists)
  }

  /// Asserts that the screen lists one Photo Group: that of the second Photo
  /// of the copies-far-apart Fixture and its two copies, saved again three
  /// months and a year later.
  @MainActor
  private func assertThePhotoGroupOfTheCopiesFarApart(in app: XCUIApplication) {
    let photoGroup = app.photoGroups.firstMatch
    XCTAssertTrue(photoGroup.waitForExistence(timeout: 10))
    XCTAssertEqual(app.photoGroups.count, 1)
    assertPhotoGroup(photoGroup, photos: 3)
  }

  /// Taps Find Similar Photos on the large Fixture, and waits until the Scan,
  /// which the Stand-ins hold, is done with the first `heldAfter` Photos.
  @MainActor
  private func startAHeldScan(in app: XCUIApplication) {
    app.startAScan()
    XCTAssertTrue(app.photosChecked("\(Self.heldAfter)", of: 100).waitForExistence(timeout: 30))
  }

  /// How many Photos of the large Fixture its Scan shows as checked so far,
  /// once it shows its count: a running Scan shows none until it has read the
  /// store and the library, and grouped the Photos again.
  @MainActor
  private func photosChecked(
    in app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line
  ) throws -> Int {
    let count = app.photosChecked("[0-9]+", of: 100)
    XCTAssertTrue(
      count.waitForExistence(timeout: 30), "the Scan shows no count", file: file, line: line)
    return try XCTUnwrap(leadingNumber(of: count.label), file: file, line: line)
  }

  /// The number a label starts with, such as 42 of "42 of 100 photos
  /// checked".
  private func leadingNumber(of label: String) -> Int? {
    Int(label.prefix { $0.isNumber })
  }
}
