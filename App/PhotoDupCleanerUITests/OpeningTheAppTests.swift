import XCTest

/// Opening the app, at launch and on each return to the foreground (spec
/// 0002, The Library Model): the Photo Groups the store kept show at once,
/// while the app checks the library for Photos that are gone, and what the
/// start screen says depends on that library check, on how the last Scan
/// ended and on the Access. After a complete Scan, a Check follows the
/// library check, which analyzes the Photos new to the library; after a
/// cancelled one, the app analyzes nothing until the User starts a Scan.
final class OpeningTheAppTests: XCTestCase {
  /// How many seconds the Stand-ins take to hand out their Photos where a
  /// test watches the library check: long enough to see "Checking for
  /// changes…" on a slow runner, and to open and change a Photo Group
  /// meanwhile.
  private static let readingPace = 20

  override func setUp() {
    continueAfterFailure = false
  }

  /// The series Fixture's Photo Groups: the first Photo and its copy, and
  /// the four shots of its series.
  @MainActor
  func testASecondLaunchShowsThePhotoGroupsWhileItChecksTheLibraryAndOnceItIsUpToDate() {
    let app = XCUIApplication.onStandIns(fixture: "series")
    app.launch()
    app.scanUntilItIsComplete(photos: 12)
    app.terminate()
    app.readTheLibrary(takingSeconds: Self.readingPace)

    app.launchAgainOnItsStore()

    XCTAssertTrue(app.checkingForChanges.waitForExistence(timeout: 10))
    assertTheSeriesPhotoGroups(in: app)
    // The User can start a Scan while the app checks (spec 0002, story 19).
    XCTAssertTrue(app.findSimilarPhotos.exists)
    XCTAssertFalse(app.noSimilarPhotosYet.exists)
    XCTAssertFalse(app.noSimilarPhotosFound.exists)
    screenshot("95-a-second-launch-shows-the-photo-groups-while-it-checks-for-changes")

    // While it checks, a Photo Group opens, and its Keepers change.
    app.photoGroups.firstMatch.tap()
    app.assertThePhotoGroupScreenShows(photos: 2)
    XCTAssertEqual(app.grid.keepMarks.count, 1)
    let notKept = app.gridPhotos.allElementsBoundByIndex.first { $0.keepMarks.count == 0 }
    notKept?.keepToggle.tap()
    XCTAssertTrue(notKept?.keepMarks.firstMatch.waitForExistence(timeout: 10) == true)
    screenshot("68-a-photo-group-opened-and-changed-while-the-app-checks-for-changes")
    app.backToSimilarPhotos.tap()
    XCTAssertTrue(app.checkingForChanges.exists, "the library check ended before the change")

    XCTAssertTrue(
      app.checkingForChanges.waitForNonExistence(timeout: TimeInterval(Self.readingPace * 3)))
    assertTheSeriesPhotoGroups(in: app)
    XCTAssertEqual(app.photoGroups.firstMatch.keepMarks.count, 2)
    app.assertNoScanRanSinceTheLaunch(of: 12)
    screenshot("96-the-photo-groups-once-the-app-has-checked-for-changes")
  }

  /// The series-changing-while-away Fixture loses the copy of its first
  /// Photo and the second shot of its series as the app leaves the
  /// foreground, as where the User deletes them in Photos meanwhile.
  @MainActor
  func testPhotosDeletedWhileTheAppWasAwayAreGoneFromThePhotoGroupsOnItsReturn() {
    let app = XCUIApplication.onStandIns(fixture: "series-changing-while-away")
    app.launch()
    app.scanUntilItIsComplete(photos: 12)
    assertTheSeriesPhotoGroups(in: app)

    sendToTheBackground(app)
    app.activate()

    // The Photo Group of the first Photo is gone, as it is left with one
    // Photo, and the series' holds three shots.
    app.assertTheTabLists(photoGroupsOf: [3])
    assertPhotoGroup(app.photoGroups.firstMatch, photos: 3)
    XCTAssertTrue(app.checkingForChanges.waitForNonExistence(timeout: 10))
    XCTAssertFalse(app.lookingThroughThePhotos.exists)
    screenshot(
      "97-photos-deleted-while-the-app-was-away-are-gone-from-the-photo-groups-on-its-return")
  }

  /// The small Fixture holds twelve different Photos, of which a Scan forms
  /// no Photo Group.
  @MainActor
  func testACompleteScanThatFoundNothingSaysSoButNotWhileTheAppChecksTheLibrary() {
    let app = XCUIApplication.onStandIns(fixture: "small")
    app.launch()

    app.scanUntilItIsComplete(photos: 12)

    XCTAssertTrue(app.noSimilarPhotosFound.waitForExistence(timeout: 10))
    XCTAssertEqual(app.photoGroups.count, 0)
    XCTAssertFalse(app.noSimilarPhotosYet.exists)
    screenshot("98-a-complete-scan-that-found-nothing-says-no-similar-photos-found")
    app.terminate()
    app.readTheLibrary(takingSeconds: Self.readingPace)

    app.launchAgainOnItsStore()

    XCTAssertTrue(app.checkingForChanges.waitForExistence(timeout: 10))
    XCTAssertFalse(app.noSimilarPhotosFound.exists)
    XCTAssertFalse(app.noSimilarPhotosYet.exists)
    XCTAssertTrue(app.findSimilarPhotos.exists)
    screenshot("99-while-the-app-checks-for-changes-it-does-not-say-no-similar-photos-found")
    XCTAssertTrue(
      app.noSimilarPhotosFound.waitForExistence(timeout: TimeInterval(Self.readingPace * 3)))
    XCTAssertFalse(app.checkingForChanges.exists)
    XCTAssertTrue(app.findSimilarPhotos.exists)
    screenshot("69-once-the-app-has-checked-for-changes-it-says-no-similar-photos-found-again")
  }

  /// As where the User reset the iPhone's privacy settings since a complete
  /// Scan of the small Fixture, which found nothing: iOS asks for Access
  /// again, and the app, which has read nothing of the library under it,
  /// shows the screen before the first Scan in place of "No similar photos
  /// found".
  @MainActor
  func testWithAccessNotYetAskedAgainAfterACompleteScanTheScreenSaysWhatTheAppDoes() {
    let app = XCUIApplication.onStandIns(fixture: "small")
    app.launch()
    app.scanUntilItIsComplete(photos: 12)
    XCTAssertTrue(app.noSimilarPhotosFound.waitForExistence(timeout: 10))
    app.terminate()
    app.setLaunchArgument("--access", to: "not-yet-asked")

    app.launchAgainOnItsStore()

    XCTAssertTrue(app.noSimilarPhotosYet.waitForExistence(timeout: 10))
    XCTAssertTrue(app.findSimilarPhotos.exists)
    XCTAssertFalse(app.noSimilarPhotosFound.exists)
    screenshot("49-with-access-not-yet-asked-again-the-screen-is-the-one-before-the-first-scan")
  }

  /// A store that spec 0001 left holds the Analyses of the last Scan, and
  /// neither its Photo Groups nor its outcome.
  @MainActor
  func testTheFirstLaunchAfterTheUpdateChecksUntilThePhotoGroupsAreFormedAndOffersAScan() {
    let app = XCUIApplication.onStandIns(fixture: "series")
    app.launch()
    app.scanUntilItIsComplete(photos: 12)
    app.terminate()
    app.readTheLibrary(takingSeconds: Self.readingPace)

    app.launchAgainAsTheFirstTimeAfterTheUpdate()

    XCTAssertTrue(app.checkingForChanges.waitForExistence(timeout: 10))
    XCTAssertEqual(app.photoGroups.count, 0)
    XCTAssertTrue(app.findSimilarPhotos.exists)
    XCTAssertFalse(app.noSimilarPhotosYet.exists)
    XCTAssertFalse(app.noSimilarPhotosFound.exists)
    screenshot(
      "47-the-first-launch-after-the-update-checks-for-changes-until-the-photo-groups-show")
    XCTAssertTrue(
      app.checkingForChanges.waitForNonExistence(timeout: TimeInterval(Self.readingPace * 3)))
    assertTheSeriesPhotoGroups(in: app)
    // No Scan outcome is kept, which counts as before the first Scan.
    app.assertNoScanRanSinceTheLaunch(of: 12)
    screenshot("48-the-first-launch-after-the-update-offers-a-scan-beside-the-photo-groups")
  }

  /// The copies-far-apart-with-another-copy Fixture is the library once the
  /// User saved a third copy of the second Photo of the copies-far-apart
  /// Fixture while the app was away: the Check at the next launch analyzes
  /// it, and it joins the Photo Group of the second Photo and its copies.
  @MainActor
  func testAPhotoNewToTheLibraryJoinsItsPhotoGroupAtTheNextLaunchWithoutAScan() {
    let app = XCUIApplication.onStandIns(fixture: "copies-far-apart")
    app.launch()
    app.scanUntilItIsComplete(photos: 8)
    assertPhotoGroup(app.photoGroups.firstMatch, photos: 3)
    app.terminate()

    app.launchAgainOnItsStore(onFixture: "copies-far-apart-with-another-copy")

    XCTAssertTrue(app.photoGroups.firstMatch.staticTexts["4 photos"].waitForExistence(timeout: 30))
    app.assertTheTabLists(photoGroupsOf: [4])
    assertPhotoGroup(app.photoGroups.firstMatch, photos: 4)
    app.assertNoScanRanSinceTheLaunch(of: 9)
    screenshot("100-a-photo-new-to-the-library-joins-its-photo-group-at-the-next-launch")
  }

  /// The copies-far-apart-gaining-a-copy-while-away Fixture gains a third
  /// copy of its second Photo as the app first leaves the foreground, and
  /// the Stand-ins hold back its thumbnail, the ninth Photo's, until the app
  /// leaves again, which pauses the Check.
  @MainActor
  func testACheckOnTheReturnSaysCheckingForChangesPausesAsTheAppLeavesAndContinuesOnItsReturn() {
    let app = XCUIApplication.onStandIns(
      fixture: "copies-far-apart-gaining-a-copy-while-away", holdingTheScanAfter: 8)
    app.launch()
    app.scanUntilItIsComplete(photos: 8)
    assertPhotoGroup(app.photoGroups.firstMatch, photos: 3)

    sendToTheBackground(app)
    app.activate()

    // The Check runs, held at the third copy: no Scan runs, and the User can
    // start one, which would take the Check's place (spec 0002, story 19).
    XCTAssertTrue(app.checkingForChanges.waitForExistence(timeout: 30))
    XCTAssertTrue(app.photosChecked("8", of: 9).waitForExistence(timeout: 30))
    XCTAssertFalse(app.lookingThroughThePhotos.exists)
    XCTAssertFalse(app.buttons["Cancel"].exists)
    XCTAssertTrue(app.findSimilarPhotos.exists)
    assertPhotoGroup(app.photoGroups.firstMatch, photos: 3)
    screenshot(
      "101-a-check-on-the-return-says-checking-for-changes-while-it-looks-at-the-new-photo")

    sendToTheBackground(app)
    app.activate()

    XCTAssertTrue(app.photoGroups.firstMatch.staticTexts["4 photos"].waitForExistence(timeout: 30))
    assertPhotoGroup(app.photoGroups.firstMatch, photos: 4)
    XCTAssertTrue(app.checkingForChanges.waitForNonExistence(timeout: 30))
    XCTAssertTrue(app.photosChecked("9", of: 9).exists)
    XCTAssertFalse(app.lookingThroughThePhotos.exists)
    XCTAssertTrue(app.findSimilarPhotos.exists)
    screenshot("102-the-check-continued-on-the-next-return-adds-the-new-photo-to-its-photo-group")
  }

  /// The Stand-ins hold the Scan of the series Fixture after its first
  /// seven Photos, the four shots of its series among them, and hold
  /// nothing at the next launch.
  @MainActor
  func testACancelledScanStaysCancelledAtTheNextLaunchUntilTheUserStartsAScan() {
    let app = XCUIApplication.onStandIns(fixture: "series", holdingTheScanAfter: 7)
    app.launch()
    app.startAScanAndCancelIt(heldAfter: 7, of: 12)
    app.terminate()
    app.holdTheScan(after: 12)

    app.launchAgainOnItsStore()

    // The Photo Group of the shots shows, and no Scan starts by itself.
    app.assertTheTabLists(photoGroupsOf: [4])
    assertPhotoGroup(app.photoGroups.firstMatch, photos: 4)
    XCTAssertTrue(app.findSimilarPhotos.waitForExistence(timeout: 30))
    XCTAssertFalse(app.lookingThroughThePhotos.waitForExistence(timeout: 5))
    XCTAssertFalse(app.checkingForChanges.exists)
    screenshot("103-a-cancelled-scan-stays-cancelled-at-the-next-launch")

    app.scanUntilItIsComplete(photos: 12)

    assertTheSeriesPhotoGroups(in: app)
    screenshot("104-the-users-tap-scans-the-photos-the-cancelled-scan-left")
  }

  /// The Stand-ins hold the Scan of the series-changing-while-away Fixture
  /// after its first seven Photos, the four shots of its series among them
  /// and not the copy of the first Photo, and the library loses that copy
  /// and the second shot as the app leaves the foreground, as where the
  /// User deletes them in Photos meanwhile.
  @MainActor
  func testAfterACancelledScanPhotosDeletedWhileTheAppWasAwayAreGoneOnItsReturnWithoutAScan() {
    let app = XCUIApplication.onStandIns(
      fixture: "series-changing-while-away", holdingTheScanAfter: 7)
    app.launch()
    app.startAScanAndCancelIt(heldAfter: 7, of: 12)
    app.assertTheTabLists(photoGroupsOf: [4])
    assertPhotoGroup(app.photoGroups.firstMatch, photos: 4)

    sendToTheBackground(app)
    app.activate()

    // The series' Photo Group holds the three shots left.
    XCTAssertTrue(app.photoGroups.firstMatch.staticTexts["3 photos"].waitForExistence(timeout: 30))
    app.assertTheTabLists(photoGroupsOf: [3])
    assertPhotoGroup(app.photoGroups.firstMatch, photos: 3)
    // Neither a Scan nor a Check analyzed anything: the Scan is still the
    // cancelled one, with its count as it stopped, which a Check would have
    // counted again among the ten Photos left.
    XCTAssertTrue(app.checkingForChanges.waitForNonExistence(timeout: 30))
    XCTAssertFalse(app.lookingThroughThePhotos.waitForExistence(timeout: 5))
    XCTAssertTrue(app.cancelled.exists)
    XCTAssertTrue(app.photosChecked("7", of: 12).exists)
    XCTAssertTrue(app.findSimilarPhotos.exists)
    screenshot(
      "105-after-a-cancelled-scan-photos-deleted-while-the-app-was-away-are-gone-on-its-return")
  }

  /// Asserts that the Similar Photos tab lists the series Fixture's two
  /// Photo Groups, newest first: the first Photo and its copy, saved a month
  /// later, and the four shots of its series.
  @MainActor
  private func assertTheSeriesPhotoGroups(
    in app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line
  ) {
    app.assertTheTabLists(photoGroupsOf: [2, 4], file: file, line: line)
    assertPhotoGroup(app.photoGroups.element(boundBy: 0), photos: 2, file: file, line: line)
    assertPhotoGroup(app.photoGroups.element(boundBy: 1), photos: 4, file: file, line: line)
  }
}
