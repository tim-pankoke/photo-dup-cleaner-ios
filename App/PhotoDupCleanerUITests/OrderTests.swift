import XCTest

/// The order of the Photo Groups to review (spec 0005, user stories 1 to
/// 14): the menu "Sort By" in the navigation bar of the Similar Photos tab,
/// beside the Settings button, with "Newest", the order before the User
/// chooses another, and "Most Photos", which lists the Photo Groups with the
/// most Photos first, those of as many newest first. The app keeps the order
/// across launches, a reset of the Settings leaves it, Done and Keep All open
/// the next Photo Group in it, and it holds while the app checks for changes,
/// during and after a Scan, and as Photo Groups come and go. The Reviewed tab
/// stays newest first, without the menu, and the Similar Photos tab shows it
/// only where it lists a Photo Group. Mostly on the
/// photo-groups-of-many-sizes Fixture, whose five Photo Groups, of 2, 4, 3,
/// 4 and 2 Photos newest first, lie in another order of their sizes
/// (`PhotoGroupsOfManySizes`).
final class OrderTests: XCTestCase {
  /// How many seconds the Stand-ins take to hand out their Photos where a
  /// test watches the library check at launch, as in `OpeningTheAppTests`.
  private static let readingPace = 20

  override func setUp() {
    continueAfterFailure = false
  }

  @MainActor
  func testTheMenuSortByOffersNewestAndMostPhotosAndMarksTheOrderChosen() {
    let app = launchedOnTheManySizesScanned()
    let settings = app.navigationBar(of: .similarPhotos).buttons["Settings"]
    XCTAssertTrue(app.sortBy.waitForExistence(timeout: 10))
    XCTAssertLessThan(app.sortBy.frame.maxX, settings.frame.minX, "Sort By is not beside the gear")
    XCTAssertEqual(app.sortBy.frame.midY, settings.frame.midY, accuracy: 2)

    app.openSortBy()

    app.assertTheMenuMarks(.newest)
    screenshot("900-the-menu-sort-by-offers-newest-and-most-photos-and-marks-newest")
    app.order(.mostPhotos).tap()

    XCTAssertTrue(app.sortByTitle.waitForNonExistence(timeout: 10))
    app.assertTheTabLists(photoGroupsOfManySizesNumbered: PhotoGroupsOfManySizes.mostPhotosFirst)
    app.assertTheSubtitle("5 groups to review")
    screenshot(
      "901-most-photos-lists-the-groups-with-the-most-photos-first-and-of-as-many-newest-first")
    app.openSortBy()
    app.assertTheMenuMarks(.mostPhotos)
    screenshot("902-the-menu-marks-most-photos-once-chosen")
    app.order(.newest).tap()

    XCTAssertTrue(app.sortByTitle.waitForNonExistence(timeout: 10))
    app.assertTheTabLists(photoGroupsOfManySizesNumbered: PhotoGroupsOfManySizes.newestFirst)
    screenshot("903-newest-lists-the-groups-newest-first-again")
  }

  /// Under Most Photos, the first Photo Group, of the fourth Photo, of four
  /// Photos: its Done opens the other of four, of the second Photo, older,
  /// where under Newest the next is of the third; and that one's Keep All
  /// opens that of three, of the third.
  @MainActor
  func testDoneAndKeepAllUnderMostPhotosOpenTheNextLargestPhotoGroupToReview() {
    let app = launchedOnTheManySizesScanned()
    app.choose(.mostPhotos)
    app.openPhotoGroup(0, photos: 4)
    app.assertThePhotoGroupScreenShows(photoGroupOfManySizesNumbered: 4)

    app.done.tap()

    app.assertThePhotoGroupScreenShows(photoGroupOfManySizesNumbered: 2)
    XCTAssertTrue(app.backToSimilarPhotos.exists)
    screenshot("904-done-under-most-photos-opens-the-next-largest-group-to-review")

    app.keepAll.tap()

    app.assertThePhotoGroupScreenShows(photoGroupOfManySizesNumbered: 3)
    screenshot("905-keep-all-under-most-photos-opens-the-next-largest-group-to-review")
    app.backToSimilarPhotos.tap()
    app.assertTheTabLists(photoGroupsOfManySizesNumbered: [3, 5, 1])
  }

  /// Done on each Photo Group under Most Photos opens the next largest, until
  /// none is left; then the Similar Photos tab says "All groups reviewed",
  /// without the menu, and the Reviewed tab lists them newest first, without
  /// it either.
  @MainActor
  func
    testWithEveryPhotoGroupReviewedUnderMostPhotosTheTabsShowNoMenuAndReviewedListsThemNewestFirst()
  {
    let app = launchedOnTheManySizesScanned()
    app.choose(.mostPhotos)
    app.openPhotoGroup(0, photos: 4)

    for number in PhotoGroupsOfManySizes.mostPhotosFirst {
      app.assertThePhotoGroupScreenShows(photoGroupOfManySizesNumbered: number)
      app.done.tap()
    }

    XCTAssertTrue(app.allPhotoGroupsReviewed.waitForExistence(timeout: 10))
    app.assertTheTabLists(photoGroupsOf: [])
    app.assertNoSortBy()
    screenshot("906-with-all-groups-reviewed-similar-photos-shows-no-menu-sort-by")
    app.goToTheReviewedTab()
    app.assertTheTabLists(photoGroupsOfManySizesNumbered: PhotoGroupsOfManySizes.newestFirst)
    app.assertNoSortBy()
    screenshot(
      "907-the-reviewed-tab-lists-its-groups-newest-first-without-the-menu-under-most-photos")
  }

  /// The User chose Most Photos, and launches the app again on the store it
  /// left, which takes a while to read the library; once it has, they reset
  /// the Settings.
  @MainActor
  func testTheOrderHoldsAfterARelaunchWhileTheAppChecksForChangesAndAfterAResetOfTheSettings() {
    let app = launchedOnTheManySizesScanned()
    app.choose(.mostPhotos)
    app.terminate()
    app.readTheLibrary(takingSeconds: Self.readingPace)

    app.launchAgainOnItsStore()

    XCTAssertTrue(app.checkingForChanges.waitForExistence(timeout: 10))
    app.assertTheTabLists(photoGroupsOfManySizesNumbered: PhotoGroupsOfManySizes.mostPhotosFirst)
    screenshot("908-after-a-relaunch-while-the-app-checks-for-changes-the-list-keeps-most-photos")
    XCTAssertTrue(app.checkingForChanges.exists, "the check ended before the screenshot")
    XCTAssertTrue(
      app.checkingForChanges.waitForNonExistence(timeout: TimeInterval(Self.readingPace * 3)))
    app.assertTheTabLists(photoGroupsOfManySizesNumbered: PhotoGroupsOfManySizes.mostPhotosFirst)
    app.openSortBy()
    app.assertTheMenuMarks(.mostPhotos)
    screenshot("909-after-a-relaunch-the-menu-marks-most-photos")
    app.order(.mostPhotos).tap()
    XCTAssertTrue(app.sortByTitle.waitForNonExistence(timeout: 10))

    openTheSettings(in: app)
    askToReset(in: app)
    answerTheQuestionToReset("Reset", in: app)
    closeTheSettings(in: app)

    app.assertTheTabLists(photoGroupsOfManySizesNumbered: PhotoGroupsOfManySizes.mostPhotosFirst)
    app.openSortBy()
    app.assertTheMenuMarks(.mostPhotos)
    screenshot("910-after-a-reset-of-the-settings-the-menu-still-marks-most-photos")
  }

  /// The first Scan is held once it has analyzed ten Photos, the five
  /// Photos, the copy of the first, the three of the second and the first of
  /// the third, and cancelled: its Photo Groups, partial, are of the second
  /// Photo, four Photos, the third, two, the newest, and the first, two. The
  /// User chooses Most Photos, and launches the app again, whose next Scan is
  /// held after thirteen, with the second copy of the third Photo and two of
  /// the fourth, and cancelled again; the Scan after it is complete.
  @MainActor
  func testTheOrderHoldsDuringAndAfterAScanAsPhotoGroupsComeWithThePartialMark() {
    let app = XCUIApplication.onStandIns(
      fixture: PhotoGroupsOfManySizes.fixture, holdingTheScanAfter: 10)
    app.launch()
    app.startAScanAndCancelIt(heldAfter: 10, of: PhotoGroupsOfManySizes.photos)
    let thirdLessItsLastCopy = PhotosWithCopiesWeeksLater.newest(ofThePhotoGroupOf: 3) - 86_400
    app.assertTheTabLists(
      photoGroupsOfSizesAndDays: [
        (2, thirdLessItsLastCopy), (4, PhotosWithCopiesWeeksLater.newest(ofThePhotoGroupOf: 2)),
        (2, PhotosWithCopiesWeeksLater.newest(ofThePhotoGroupOf: 1)),
      ])

    app.choose(.mostPhotos)

    app.assertTheTabLists(
      photoGroupsOfSizesAndDays: [
        (4, PhotosWithCopiesWeeksLater.newest(ofThePhotoGroupOf: 2)), (2, thirdLessItsLastCopy),
        (2, PhotosWithCopiesWeeksLater.newest(ofThePhotoGroupOf: 1)),
      ])
    XCTAssertTrue(app.staticTexts["Partial: 10 of 15 photos checked"].exists, "no partial mark")
    screenshot("911-under-most-photos-the-groups-of-a-cancelled-scan-keep-the-partial-mark")
    app.terminate()
    app.holdTheScan(after: 13)
    app.launchAgainOnItsStore()

    app.startAHeldScan(heldAfter: 13, of: PhotoGroupsOfManySizes.photos)

    XCTAssertTrue(app.lookingThroughThePhotos.exists)
    app.assertTheTabLists(
      photoGroupsOfSizesAndDays: [
        (4, PhotosWithCopiesWeeksLater.newest(ofThePhotoGroupOf: 2)), (2, thirdLessItsLastCopy),
        (2, PhotosWithCopiesWeeksLater.newest(ofThePhotoGroupOf: 1)),
      ])
    screenshot("912-during-a-scan-the-list-keeps-most-photos")
    XCTAssertTrue(app.lookingThroughThePhotos.exists, "the Scan ended before the screenshot")
    app.buttons["Cancel"].tap()
    XCTAssertTrue(app.cancelled.waitForExistence(timeout: 10))

    // The third Photo's group holds its two copies, and the fourth's, of
    // three too and newer, comes.
    let fourthLessItsLastCopy = PhotosWithCopiesWeeksLater.newest(ofThePhotoGroupOf: 4) - 86_400
    app.assertTheTabLists(
      photoGroupsOfSizesAndDays: [
        (4, PhotosWithCopiesWeeksLater.newest(ofThePhotoGroupOf: 2)), (3, fourthLessItsLastCopy),
        (3, PhotosWithCopiesWeeksLater.newest(ofThePhotoGroupOf: 3)),
        (2, PhotosWithCopiesWeeksLater.newest(ofThePhotoGroupOf: 1)),
      ])
    XCTAssertTrue(app.staticTexts["Partial: 13 of 15 photos checked"].exists, "no partial mark")
    screenshot("913-after-a-scan-groups-that-came-take-their-places-under-most-photos")

    app.scanUntilItIsComplete(photos: PhotoGroupsOfManySizes.photos)

    app.assertTheTabLists(photoGroupsOfManySizesNumbered: PhotoGroupsOfManySizes.mostPhotosFirst)
    XCTAssertFalse(app.staticText(matching: "Partial: .*").exists, "a partial mark")
    screenshot("914-after-a-complete-scan-the-list-keeps-most-photos")
  }

  /// Under Most Photos, the User reviews the Photo Group of the second Photo,
  /// of four Photos, and leaves the app, while its first copy is deleted in
  /// Photos: on the return, the group holds three, is to review again with
  /// the mark of a change since the User's Decision, and takes its place
  /// among those of three, after the newer one of the third Photo.
  @MainActor
  func testAPhotoGroupChangedSinceItsDecisionTakesItsPlaceUnderMostPhotosWithItsMark() {
    let app = XCUIApplication.onStandIns(fixture: PhotoGroupsOfManySizes.fixtureChangingWhileAway)
    app.launch()
    app.scanUntilItIsComplete(photos: PhotoGroupsOfManySizes.photos)
    app.choose(.mostPhotos)
    app.openPhotoGroup(1, photos: 4)
    app.done.tap()
    app.assertThePhotoGroupScreenShows(photoGroupOfManySizesNumbered: 3)
    app.backToSimilarPhotos.tap()
    app.assertTheTabLists(photoGroupsOfManySizesNumbered: [4, 3, 5, 1])

    sendToTheBackground(app)
    app.activate()

    XCTAssertTrue(app.checkingForChanges.waitForNonExistence(timeout: 30))
    app.assertTheTabLists(
      photoGroupsOfSizesAndDays: [
        (4, PhotosWithCopiesWeeksLater.newest(ofThePhotoGroupOf: 4)),
        (3, PhotosWithCopiesWeeksLater.newest(ofThePhotoGroupOf: 3)),
        (3, PhotosWithCopiesWeeksLater.newest(ofThePhotoGroupOf: 2)),
        (2, PhotosWithCopiesWeeksLater.newest(ofThePhotoGroupOf: 5)),
        (2, PhotosWithCopiesWeeksLater.newest(ofThePhotoGroupOf: 1)),
      ])
    let changed = app.photoGroups.element(boundBy: 2)
    XCTAssertTrue(changed.changedSinceTheDecision.exists, "no mark of the change")
    XCTAssertEqual(
      (0..<5).map { app.photoGroups.element(boundBy: $0).changedSinceTheDecision.exists },
      [false, false, true, false, false], "the marks of a change")
    app.assertTheSubtitle("5 groups to review")
    screenshot(
      "915-a-group-changed-since-its-decision-takes-its-place-under-most-photos-with-its-mark")
  }

  /// The User selects the Photos of the Photo Groups of the second and the
  /// third Photo alone in the Stand-ins' picker: four Photos and three, the
  /// newer the smaller.
  @MainActor
  func testUnderLimitedAccessTheOrdersWorkAsWithFullAccess() {
    let app = XCUIApplication.onStandIns(fixture: PhotoGroupsOfManySizes.fixture, access: "limited")
    app.launch()
    app.selectInTheStandInsPicker(
      ["2", "3", "copy-2-1", "copy-2-2", "copy-2-3", "copy-3-1", "copy-3-2"].map {
        "\(PhotoGroupsOfManySizes.fixture)-\($0)"
      })
    app.scanUntilItIsComplete(photos: 7)
    app.assertTheTabLists(photoGroupsOfManySizesNumbered: [3, 2])

    app.choose(.mostPhotos)

    app.assertTheTabLists(photoGroupsOfManySizesNumbered: [2, 3])
    XCTAssertTrue(app.buttons["Change Selected Photos"].exists, "the Access is not limited")
    screenshot("916-under-limited-access-most-photos-lists-the-largest-group-first")
    app.openSortBy()
    app.assertTheMenuMarks(.mostPhotos)
    screenshot("917-under-limited-access-the-menu-marks-most-photos")
  }

  /// The small Fixture: twelve different Photos, of which a Scan forms no
  /// Photo Group.
  @MainActor
  func testBeforeTheFirstScanAndWithNoSimilarPhotosFoundThereIsNoMenu() {
    let app = XCUIApplication.onStandIns(fixture: "small")
    app.launch()

    XCTAssertTrue(app.noSimilarPhotosYet.waitForExistence(timeout: 10))
    app.assertNoSortBy()
    screenshot("918-before-the-first-scan-there-is-no-menu-sort-by")

    app.scanUntilItIsComplete(photos: 12)

    XCTAssertTrue(app.noSimilarPhotosFound.waitForExistence(timeout: 10))
    app.assertNoSortBy()
    screenshot("919-with-no-similar-photos-found-there-is-no-menu-sort-by")
  }

  /// As where the User took the app's Access away in Settings since a Scan
  /// of the photo-groups-of-many-sizes Fixture under Most Photos.
  @MainActor
  func testWithoutAccessThereIsNoMenu() {
    let app = launchedOnTheManySizesScanned()
    app.choose(.mostPhotos)
    app.terminate()
    app.setLaunchArgument("--access", to: "denied")

    app.launchAgainOnItsStore()

    XCTAssertTrue(app.noAccessToPhotos.waitForExistence(timeout: 10))
    app.assertNoSortBy()
    screenshot("920-without-access-there-is-no-menu-sort-by")
  }

  /// The app launched on the Stand-ins with the photo-groups-of-many-sizes
  /// Fixture, once its Scan is complete, on the Similar Photos tab with its
  /// five Photo Groups, newest first, all to review.
  @MainActor
  private func launchedOnTheManySizesScanned(
    file: StaticString = #filePath, line: UInt = #line
  ) -> XCUIApplication {
    let app = XCUIApplication.onStandIns(fixture: PhotoGroupsOfManySizes.fixture)
    app.launch()
    app.scanUntilItIsComplete(photos: PhotoGroupsOfManySizes.photos, file: file, line: line)
    app.assertTheTabLists(
      photoGroupsOfManySizesNumbered: PhotoGroupsOfManySizes.newestFirst, file: file, line: line)
    return app
  }
}
