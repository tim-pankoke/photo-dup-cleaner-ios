import XCTest

// Deleting the Photos of the reviewed Photo Groups that are not their
// Keepers (spec 0002, Deletion), from the Delete button pinned at the bottom
// of the Reviewed tab (spec 0003, Reviewed), on the reviewed Fixtures: of
// the three Photo Groups of three Photos each, newest first, the User
// reviewed the first and the last, keeping one Photo of each, and has yet to
// review the one between them. So the Similar Photos tab lists that one to
// review, and the Reviewed tab the two reviewed, and a Deletion deletes four
// Photos, of which the Stand-ins' question asks in place of iOS's.
final class DeletingTests: XCTestCase {
  override func setUp() {
    continueAfterFailure = false
  }

  @MainActor
  func testTheDeleteButtonSaysHowManyPhotosOfTheReviewedPhotoGroupsItDeletes() {
    let app = launchedOnTheReviewedPhotoGroups()

    app.assertTheDeleteButtonDeletes(photos: 4)
    XCTAssertTrue(app.deleteButton.isEnabled)
    XCTAssertFalse(app.deletingWaitsForTheScan.exists)
    XCTAssertFalse(app.deletingWaitsForTheCheck.exists)
    XCTAssertFalse(app.staticTexts["Only the groups you reviewed."].exists)
    screenshot("620-the-delete-button-says-how-many-photos-of-the-reviewed-photo-groups-it-deletes")
    app.goToTheSimilarPhotosTab()
    XCTAssertFalse(app.deleteButton.exists)
  }

  /// The many-reviewed Fixture: eight reviewed Photo Groups of a Photo and
  /// its copy, more than the screen holds, of which a Deletion deletes the
  /// eight copies. The Delete button stays where it is as the User scrolls
  /// the list to its end.
  @MainActor
  func testTheDeleteButtonIsPinnedUnderMoreReviewedPhotoGroupsThanTheScreenHolds() {
    let app = XCUIApplication.onStandIns(fixture: "many-reviewed")
    app.launch()
    app.scanUntilItIsComplete(photos: 16)
    XCTAssertTrue(app.allPhotoGroupsReviewed.waitForExistence(timeout: 10))
    app.goToReviewed.tap()

    app.assertTheDeleteButtonDeletes(photos: 8)

    XCTAssertTrue(app.deleteButton.isEnabled)
    let pinned = app.deleteButton.frame
    let rows = app.photoGroups.allElementsBoundByIndex
    XCTAssertLessThan(
      rows.filter { $0.isHittable && $0.frame.maxY <= pinned.minY }.count, 8,
      "the screen shows every reviewed Photo Group")
    XCTAssertTrue(
      rows.contains { $0.frame.maxY > pinned.minY }, "the list ends above the Delete button")
    screenshot("712-the-delete-button-is-pinned-under-more-reviewed-groups-than-the-screen-holds")

    let list = app.collectionViews.firstMatch
    for _ in 0..<3 { list.swipeUp() }

    XCTAssertEqual(app.deleteButton.frame, pinned)
    app.assertTheDeleteButtonIsPinned()
    let last = app.photoGroups.allElementsBoundByIndex.last
    XCTAssertLessThanOrEqual(
      last?.frame.maxY ?? .infinity, pinned.minY, "the last Photo Group lies under the button")
    screenshot("713-the-delete-button-stays-pinned-at-the-end-of-the-reviewed-groups")
  }

  /// The series Fixture, both of whose Photo Groups the User keeps whole
  /// with Keep All: a Deletion would delete no Photo, so no Delete button
  /// shows.
  @MainActor
  func testWhereOnlyPhotoGroupsKeptWholeAreReviewedTheReviewedTabShowsNoDeleteButton() {
    let app = XCUIApplication.onStandIns(fixture: "series")
    app.launch()
    app.scanUntilItIsComplete(photos: 12)
    app.openPhotoGroup(0, photos: 2)
    app.keepAll.tap()
    app.assertThePhotoGroupScreenShows(photos: 4)
    app.keepAll.tap()
    XCTAssertTrue(app.allPhotoGroupsReviewed.waitForExistence(timeout: 10))

    app.goToReviewed.tap()

    XCTAssertTrue(app.reviewedTab.wait(for: \.isSelected, toEqual: true, timeout: 10))
    app.assertTheTabLists(photoGroupsOf: [2, 4])
    XCTAssertFalse(app.deleteButton.exists)
    XCTAssertFalse(app.noReviewedPhotoGroups.exists)
    screenshot(
      "714-where-only-groups-kept-whole-are-reviewed-the-reviewed-tab-has-no-delete-button")
  }

  @MainActor
  func testTheSummarySaysHowManyPhotosGoAndStayAndWhereTheyGoAndItsCancelChangesNothing() {
    let app = launchedOnTheReviewedPhotoGroups()

    app.openTheDeletionSummary()

    XCTAssertTrue(app.staticTexts["4 photos will be deleted"].exists)
    XCTAssertTrue(app.staticTexts["2 photos will stay"].exists)
    XCTAssertTrue(
      app.staticText(matching: ".*Recently Deleted.*iCloud Photos.*all your devices.*").exists)
    XCTAssertEqual(app.confirmDeletion.label, "Delete 4 Photos")
    screenshot("621-the-summary-says-how-many-photos-go-and-stay-and-where-they-go")
    app.navigationBars["Delete Photos"].buttons["Cancel"].tap()

    XCTAssertTrue(app.confirmDeletion.waitForNonExistence(timeout: 10))
    app.assertTheTabs(toReview: [3], reviewed: [3, 3])
    app.assertTheDeleteButtonDeletes(photos: 4)
  }

  // The space a Deletion frees, from the sizes of the Photos it deletes,
  // which the library knows from iOS 27 on, and not always.

  /// The reviewed-with-sizes Fixture: the library knows the size of every
  /// Photo, and the four the Deletion deletes take 11 MB together. The
  /// sizes are written as in the locale of the United States, as the
  /// simulator's own may write "5,2 MB".
  @MainActor
  func testWhereTheLibraryKnowsEverySizeTheSummarySaysAboutHowMuchSpaceItFrees() {
    let app = launchedOnTheReviewedPhotoGroups(
      fixture: "reviewed-with-sizes", inTheLocale: "en_US")

    app.openTheDeletionSummary()

    XCTAssertTrue(
      app.staticTexts["Frees about 11 MB once Recently Deleted is emptied"]
        .waitForExistence(timeout: 10))
    XCTAssertTrue(app.staticTexts["4 photos will be deleted"].exists)
    screenshot("630-the-summary-says-about-how-much-space-the-deletion-frees")
  }

  /// The reviewed-with-some-sizes Fixture: the library does not know the
  /// sizes of two of the four Photos, and the other two take 5.2 MB.
  @MainActor
  func testWhereTheLibraryDoesNotKnowSomeSizesTheSummarySaysAtLeastTheSpaceOfTheOthers() {
    let app = launchedOnTheReviewedPhotoGroups(
      fixture: "reviewed-with-some-sizes", inTheLocale: "en_US")

    app.openTheDeletionSummary()

    XCTAssertTrue(
      app.staticTexts["Frees at least 5.2 MB once Recently Deleted is emptied"]
        .waitForExistence(timeout: 10))
    screenshot("631-where-some-sizes-are-unknown-the-summary-says-at-least-the-space-it-frees")
  }

  /// The reviewed Fixture, as on iOS 26, where PhotoKit tells no size.
  @MainActor
  func testWhereTheLibraryKnowsNoSizeTheSummarySaysNothingOfTheSpace() {
    let app = launchedOnTheReviewedPhotoGroups()

    app.openTheDeletionSummary()

    XCTAssertTrue(app.staticTexts["4 photos will be deleted"].exists)
    XCTAssertFalse(app.staticText(matching: "Frees .*").waitForExistence(timeout: 5))
    screenshot("632-where-no-size-is-known-the-summary-says-nothing-of-the-space")
  }

  @MainActor
  func testIOSAsksOnceForAllThePhotosAndOnceDeletedTheirPhotoGroupsAreGone() {
    let app = launchedOnTheReviewedPhotoGroups()
    app.confirmTheDeletion()

    let question = app.standInsQuestion(toDelete: 4)
    XCTAssertTrue(question.buttons["Delete"].exists)
    XCTAssertTrue(question.buttons["Don’t Allow"].exists)
    screenshot("622-ios-asks-once-for-all-the-photos-in-the-stand-ins-question")
    app.answer(question, with: "Delete")

    app.assertTheDeletionCameTo("4 Photos Deleted")
    XCTAssertTrue(app.staticTexts["They are in Recently Deleted in Photos."].exists)
    XCTAssertFalse(app.standInsQuestionToDelete.exists)
    screenshot("623-once-deleted-the-app-says-how-many-photos-it-deleted")
    app.doneWithTheDeletion.tap()

    // The Photo Groups deleted from leave the Reviewed tab, which stays the
    // tab selected.
    XCTAssertTrue(app.doneWithTheDeletion.waitForNonExistence(timeout: 10))
    app.assertTheTabBar(selecting: .reviewed)
    app.assertTheTabLists(photoGroupsOf: [])
    XCTAssertFalse(app.deleteButton.exists)
    screenshot("715-once-deleted-the-photo-groups-deleted-from-leave-the-reviewed-tab")
    app.assertTheTabs(toReview: [3], reviewed: [])
    app.terminate()

    // The library as the Deletion left it, which the Stand-ins of a new
    // launch would otherwise hold whole again.
    app.launchAgainOnItsStore(onFixture: "reviewed-once-deleted")

    app.assertTheTabs(toReview: [3], reviewed: [])
    app.goToTheSimilarPhotosTab()
    XCTAssertTrue(app.checkingForChanges.waitForNonExistence(timeout: 30))
    app.assertTheTabs(toReview: [3], reviewed: [])
    XCTAssertFalse(app.deleteButton.exists)
  }

  @MainActor
  func testDontAllowChangesNothingAndKeepsTheReviews() {
    let app = launchedOnTheReviewedPhotoGroups()
    app.confirmTheDeletion()

    app.answer(app.standInsQuestion(toDelete: 4), with: "Don’t Allow")

    XCTAssertTrue(app.confirmDeletion.waitForNonExistence(timeout: 10))
    XCTAssertTrue(app.navigationBars["Delete Photos"].waitForNonExistence(timeout: 10))
    app.assertTheTabs(toReview: [3], reviewed: [3, 3])
    app.assertTheDeleteButtonDeletes(photos: 4)
    screenshot("624-after-dont-allow-nothing-changed-and-the-reviews-are-kept")
  }

  /// The reviewed-changing-before-deleting Fixture: the User marks a Photo
  /// that the Deletion would delete a favorite after the app last read the
  /// library, so its Photo Group is left out, and the Stand-ins ask about
  /// the two shots alone.
  @MainActor
  func testAPhotoGroupWhosePhotoChangedRightBeforeDeletingComesBackForReview() {
    let app = launchedOnTheReviewedPhotoGroups(fixture: "reviewed-changing-before-deleting")
    app.confirmTheDeletion()

    app.answer(app.standInsQuestion(toDelete: 2), with: "Delete")

    app.assertTheDeletionCameTo("2 Photos Deleted")
    XCTAssertTrue(
      app.staticTexts["Photos changed since your review, so 1 group came back for review."]
        .exists)
    screenshot("625-a-photo-group-whose-photo-changed-right-before-deleting-came-back-for-review")
    app.doneWithTheDeletion.tap()

    // The newest Photo Group, back among those to review on the Similar
    // Photos tab, before the one the User has yet to review; the shots' is
    // gone, and the Reviewed tab, still the one selected, lists none.
    XCTAssertTrue(app.doneWithTheDeletion.waitForNonExistence(timeout: 10))
    app.assertTheTabBar(selecting: .reviewed)
    app.assertTheTabs(toReview: [3, 3], reviewed: [])
    XCTAssertFalse(app.deleteButton.exists)
    app.goToTheSimilarPhotosTab()
    screenshot("6250-the-photo-group-sent-back-is-among-those-to-review-again")
  }

  /// The reviewed-all-changing-before-deleting Fixture: the User also
  /// deletes a shot that the Deletion would delete in Photos, so both
  /// reviewed Photo Groups are left out, and the Stand-ins ask nothing.
  @MainActor
  func testWhereNothingIsLeftToDeleteTheAppSaysSoAndIOSAsksNothing() {
    let app = launchedOnTheReviewedPhotoGroups(fixture: "reviewed-all-changing-before-deleting")

    app.confirmTheDeletion()

    app.assertTheDeletionCameTo("Nothing to Delete")
    XCTAssertTrue(
      app.staticTexts["Photos changed since your review, so 2 groups came back for review."]
        .exists)
    XCTAssertFalse(app.standInsQuestionToDelete.exists)
    screenshot("626-where-nothing-is-left-to-delete-the-app-says-so-and-ios-asks-nothing")
    app.doneWithTheDeletion.tap()
    // The library check drops the shot that is gone.
    app.assertTheTabs(toReview: [3, 3, 2], reviewed: [])
    XCTAssertFalse(app.deleteButton.exists)
  }

  @MainActor
  func testWhereDeletingFailsTheAppShowsWhyAndChangesNothing() {
    let app = launchedOnTheReviewedPhotoGroups(answeringTheDeletion: "fails")
    app.confirmTheDeletion()

    app.answer(app.standInsQuestion(toDelete: 4), with: "Delete")

    app.assertTheDeletionCameTo("Could Not Delete")
    XCTAssertTrue(
      app.staticTexts["The operation couldn’t be completed. (Stand-ins: the library is busy.)"]
        .exists)
    XCTAssertTrue(app.staticTexts["Your reviews are kept."].exists)
    screenshot("627-where-deleting-fails-the-app-shows-why")
    app.doneWithTheDeletion.tap()
    app.assertTheTabs(toReview: [3], reviewed: [3, 3])
    app.assertTheDeleteButtonDeletes(photos: 4)
  }

  /// The Stand-ins never ask, as iOS never asks about some Photos: after
  /// waiting ten seconds, the screen adds that the app may have to be
  /// launched again.
  @MainActor
  func testWhileItWaitsForIOSTheScreenSaysSoAndLaterThatTheAppMayHaveToBeLaunchedAgain() {
    let app = launchedOnTheReviewedPhotoGroups(answeringTheDeletion: "never-asks")
    app.confirmTheDeletion()

    XCTAssertTrue(app.staticTexts["Waiting for iOS…"].waitForExistence(timeout: 10))
    let launchAgain = app.staticText(
      matching: "If no question appears, you may have to close Photo Cleaner and open it again.")
    XCTAssertFalse(launchAgain.exists)
    XCTAssertTrue(launchAgain.waitForExistence(timeout: 30))
    XCTAssertTrue(app.staticTexts["Waiting for iOS…"].exists)
    XCTAssertFalse(app.standInsQuestionToDelete.exists)
    screenshot("628-while-it-waits-for-ios-the-screen-says-so-and-later-to-launch-the-app-again")
  }

  @MainActor
  func testWhileTheAppChecksForChangesTheDeleteButtonWaits() {
    let app = launchedOnTheReviewedPhotoGroups()
    app.terminate()
    app.readTheLibrary(takingSeconds: 15)

    app.launchAgainOnItsStore()

    XCTAssertTrue(app.checkingForChanges.waitForExistence(timeout: 10))
    app.assertTheDeleteButtonDeletes(photos: 4)
    XCTAssertFalse(app.deleteButton.isEnabled)
    XCTAssertTrue(app.deletingWaitsForTheCheck.exists)
    screenshot("629-while-the-app-checks-for-changes-the-delete-button-waits")
    XCTAssertTrue(app.deletingWaitsForTheCheck.exists, "the check ended before the screenshot")

    XCTAssertTrue(app.deleteButton.wait(for: \.isEnabled, toEqual: true, timeout: 30))
    XCTAssertFalse(app.deletingWaitsForTheCheck.exists)
    app.assertTheDeleteButtonIsPinned()
    app.goToTheSimilarPhotosTab()
    XCTAssertFalse(app.checkingForChanges.exists)
  }

  /// The reviewed-with-a-new-photo Fixture: the User took a Photo since the
  /// review, which the Scan analyzes alone, held before it does, while the
  /// Photo Groups of the others show. Held after the 13 older Photos, the
  /// Stand-ins hold back the new Photo's thumbnail alone, so the list shows
  /// the others' thumbnails. The User cancelled the first Scan there: after
  /// a complete one, the launch's Check would analyze the new Photo, and a
  /// Scan started meanwhile would end the hold as it takes the Check's place.
  @MainActor
  func testWhileAScanRunsTheDeleteButtonWaits() {
    let app = XCUIApplication.onStandIns(
      fixture: "reviewed-with-a-new-photo", holdingTheScanAfter: 13)
    app.launch()
    app.startAScanAndCancelIt(heldAfter: 13, of: 14)
    app.assertTheTabs(toReview: [3], reviewed: [3, 3])
    app.terminate()
    app.launchAgainOnItsStore()
    XCTAssertTrue(app.checkingForChanges.waitForNonExistence(timeout: 30))

    app.startAHeldScan(heldAfter: 13, of: 14)

    XCTAssertTrue(app.lookingThroughThePhotos.exists)
    app.assertTheDeleteButtonDeletes(photos: 4)
    XCTAssertFalse(app.deleteButton.isEnabled)
    XCTAssertTrue(app.deletingWaitsForTheScan.exists)
    screenshot("6290-while-a-scan-runs-the-delete-button-waits")
    XCTAssertTrue(app.deletingWaitsForTheScan.exists, "the Scan ended before the screenshot")

    app.goToTheSimilarPhotosTab()
    XCTAssertTrue(app.lookingThroughThePhotos.exists)
    let cancel = app.buttons["Cancel"]
    app.scrollUp(to: cancel)
    cancel.tap()

    XCTAssertTrue(app.cancelled.waitForExistence(timeout: 10))
    app.assertTheDeleteButtonDeletes(photos: 4)
    XCTAssertTrue(app.deleteButton.wait(for: \.isEnabled, toEqual: true, timeout: 30))
    XCTAssertFalse(app.deletingWaitsForTheScan.exists)
    XCTAssertFalse(app.staticTexts["Only the groups you reviewed."].exists)
  }
}
