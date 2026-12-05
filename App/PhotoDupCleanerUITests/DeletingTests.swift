import XCTest

// Deleting the Photos of the reviewed Photo Groups that are not their
// Keepers (spec 0002, Deletion), on the reviewed Fixtures: of the three
// Photo Groups of three Photos each, newest first, the User reviewed the
// first and the last, keeping one Photo of each, and has yet to review the
// one between them. So the list shows that one to review, and the two in
// its Reviewed section, and a Deletion deletes four Photos, of which the
// Stand-ins' question asks in place of iOS's.
final class DeletingTests: XCTestCase {
  override func setUp() {
    continueAfterFailure = false
  }

  @MainActor
  func testTheDeleteButtonSaysHowManyPhotosOfTheReviewedPhotoGroupsItDeletes() {
    let app = launchedOnTheReviewedPhotoGroups()

    app.assertTheDeleteButtonDeletes(photos: 4)
    XCTAssertTrue(app.deleteButton.isEnabled)
    XCTAssertTrue(app.staticTexts["Only the groups you reviewed."].exists)
    screenshot("620-the-delete-button-says-how-many-photos-of-the-reviewed-photo-groups-it-deletes")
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
    app.assertTheList(toReview: [3], reviewed: [3, 3])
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

    app.assertTheList(toReview: [3], reviewed: [])
    XCTAssertFalse(app.deleteButton.exists)
    app.terminate()

    // The library as the Deletion left it, which the Stand-ins of a new
    // launch would otherwise hold whole again.
    app.launchAgainOnItsStore(onFixture: "reviewed-once-deleted")

    app.assertTheList(toReview: [3], reviewed: [])
    XCTAssertTrue(app.checkingForChanges.waitForNonExistence(timeout: 30))
    app.assertTheList(toReview: [3], reviewed: [])
    XCTAssertFalse(app.deleteButton.exists)
  }

  @MainActor
  func testDontAllowChangesNothingAndKeepsTheReviews() {
    let app = launchedOnTheReviewedPhotoGroups()
    app.confirmTheDeletion()

    app.answer(app.standInsQuestion(toDelete: 4), with: "Don’t Allow")

    XCTAssertTrue(app.confirmDeletion.waitForNonExistence(timeout: 10))
    XCTAssertTrue(app.navigationBars["Delete Photos"].waitForNonExistence(timeout: 10))
    app.assertTheList(toReview: [3], reviewed: [3, 3])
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

    // The newest Photo Group, back among those to review, before the one
    // the User has yet to review; the shots' is gone.
    XCTAssertTrue(app.doneWithTheDeletion.waitForNonExistence(timeout: 10))
    app.assertTheList(toReview: [3, 3], reviewed: [])
    XCTAssertFalse(app.deleteButton.exists)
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
    app.assertTheList(toReview: [3, 3, 2], reviewed: [])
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
    app.assertTheList(toReview: [3], reviewed: [3, 3])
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
    XCTAssertTrue(
      app.staticTexts["Deleting waits until Photo Cleaner has checked for changes."].exists)
    screenshot("629-while-the-app-checks-for-changes-the-delete-button-waits")
    XCTAssertTrue(app.checkingForChanges.exists, "the check ended before the screenshot")

    XCTAssertTrue(app.deleteButton.wait(for: \.isEnabled, toEqual: true, timeout: 30))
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
    app.assertTheList(toReview: [3], reviewed: [3, 3])
    app.terminate()
    app.launchAgainOnItsStore()
    XCTAssertTrue(app.checkingForChanges.waitForNonExistence(timeout: 30))

    app.startAHeldScan(heldAfter: 13, of: 14)

    XCTAssertTrue(app.lookingThroughThePhotos.exists)
    app.assertTheDeleteButtonDeletes(photos: 4)
    XCTAssertFalse(app.deleteButton.isEnabled)
    XCTAssertTrue(
      app.staticTexts["Deleting waits until Photo Cleaner has looked through your photos."].exists)
    screenshot("6290-while-a-scan-runs-the-delete-button-waits")
    XCTAssertTrue(app.lookingThroughThePhotos.exists, "the Scan ended before the screenshot")

    let cancel = app.buttons["Cancel"]
    app.scrollUp(to: cancel)
    cancel.tap()

    XCTAssertTrue(app.cancelled.waitForExistence(timeout: 10))
    app.assertTheDeleteButtonDeletes(photos: 4)
    XCTAssertTrue(app.deleteButton.wait(for: \.isEnabled, toEqual: true, timeout: 30))
    XCTAssertTrue(app.staticTexts["Only the groups you reviewed."].exists)
  }

  /// The app launched on the Stand-ins with the reviewed Fixture named, or
  /// one of its kin, on an empty store that holds its Decisions, answering
  /// a Deletion as `--deletion` names, where given, and in the locale named,
  /// such as `en_US`, or else the simulator's, once its Scan is complete, on
  /// the list of its three Photo Groups, one to review and two reviewed.
  @MainActor
  private func launchedOnTheReviewedPhotoGroups(
    fixture: String = "reviewed", answeringTheDeletion deletion: String? = nil,
    inTheLocale locale: String? = nil, file: StaticString = #filePath, line: UInt = #line
  ) -> XCUIApplication {
    let app = XCUIApplication.onStandIns(fixture: fixture)
    if let deletion { app.setLaunchArgument("--deletion", to: deletion) }
    if let locale { app.setLaunchArgument("-AppleLocale", to: locale) }
    app.launch()
    app.scanUntilItIsComplete(photos: 13, file: file, line: line)
    app.assertTheList(toReview: [3], reviewed: [3, 3], file: file, line: line)
    return app
  }
}
