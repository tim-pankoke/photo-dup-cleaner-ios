import XCTest

/// The number of Photo Groups each tab lists, which its navigation bar says
/// under its title (spec 0004): "2 groups to review" on the Similar Photos
/// tab and "2 groups" on the Reviewed tab, "1 group" in the singular, the
/// number written as the locale writes it; nothing where the tab lists none,
/// and nothing without Access. The tab bar carries no badge, and a Photo
/// Group screen no number. Each number follows the Photo Groups its tab
/// lists: after a Scan, Done, Keep All, a toggle of Keep, the library check
/// at launch and a Deletion. `assertTheTabLists(photoGroupsOf:)` checks the
/// number beside the Photo Groups it counts, in every UI test that calls it.
final class NumberOfPhotoGroupsTests: XCTestCase {
  /// How many seconds the Stand-ins take to hand out their Photos where a
  /// test watches the library check at launch, as in `OpeningTheAppTests`.
  private static let readingPace = 20

  override func setUp() {
    continueAfterFailure = false
  }

  /// The series Fixture's two Photo Groups: its first Photo with its copy,
  /// and the four shots of its series.
  @MainActor
  func testAfterAScanSimilarPhotosSaysHowManyPhotoGroupsAreToReviewAndTheEmptyReviewedTabNothing() {
    let app = XCUIApplication.onStandIns(fixture: "series")
    app.launch()

    app.scanUntilItIsComplete(photos: 12)

    app.assertTheTabLists(photoGroupsOf: [2, 4])
    app.assertTheSubtitle("2 groups to review")
    app.assertTheTabBar(selecting: .similarPhotos)
    screenshot("800-after-a-scan-similar-photos-says-how-many-photo-groups-are-to-review")
    app.goToTheReviewedTab()
    app.assertTheTabLists(photoGroupsOf: [])
    app.assertTheSubtitle(nil)
    screenshot("801-the-empty-reviewed-tab-says-no-number")
  }

  /// The copies-far-apart Fixture's one Photo Group: its second Photo and
  /// its two copies.
  @MainActor
  func testOnePhotoGroupToReviewIsInTheSingular() {
    let app = XCUIApplication.onStandIns(fixture: "copies-far-apart")
    app.launch()

    app.scanUntilItIsComplete(photos: 8)

    app.assertTheTabLists(photoGroupsOf: [3])
    app.assertTheSubtitle("1 group to review")
    screenshot("802-one-group-to-review-is-in-the-singular")
  }

  @MainActor
  func testTheReviewedTabSaysHowManyPhotoGroupsItLists() {
    let app = launchedOnTheReviewedPhotoGroups()

    app.goToTheReviewedTab()

    app.assertTheTabLists(photoGroupsOf: [3, 3])
    app.assertTheSubtitle("2 groups")
    app.assertTheTabBar(selecting: .reviewed)
    screenshot("803-the-reviewed-tab-says-how-many-photo-groups-it-lists")
  }

  /// The thousand-copies Fixture: a thousand Photo Groups of a Photo and its
  /// copy, in the locale of the United States, which groups the digits as
  /// "1,000", where the simulator's own may write "1.000".
  @MainActor
  func testTheNumberIsWrittenAsTheLocaleWritesIt() {
    let app = XCUIApplication.onStandIns(fixture: "thousand-copies")
    app.setLaunchArgument("-AppleLocale", to: "en_US")
    app.launch()

    app.startAScan()

    XCTAssertTrue(
      app.staticTexts["2,000 of 2,000 photos checked"].waitForExistence(timeout: 120),
      "the Scan of two thousand Photos does not end")
    XCTAssertTrue(app.findSimilarPhotos.waitForExistence(timeout: 60))
    app.assertTheSubtitle("1,000 groups to review", within: 30)
    screenshot("804-the-number-is-written-as-the-locale-writes-it")
  }

  /// Done moves the series Fixture's first Photo Group to the Reviewed tab,
  /// Keep All the second, and a toggle of Keep on the first, opened from the
  /// Reviewed tab, moves it back to review; neither Photo Group screen says
  /// a number.
  @MainActor
  func testDoneKeepAllAndAToggleOfKeepMoveAPhotoGroupFromOneNumberToTheOther() throws {
    let app = XCUIApplication.onStandIns(fixture: "series")
    app.launch()
    app.scanUntilItIsComplete(photos: 12)
    app.assertTheTabs(toReview: [2, 4], reviewed: [])
    app.openPhotoGroup(0, photos: 2)
    app.assertThePhotoGroupScreenSaysNoNumberOfPhotoGroups(photos: 2)

    app.done.tap()

    app.assertThePhotoGroupScreenShows(photos: 4)
    app.assertThePhotoGroupScreenSaysNoNumberOfPhotoGroups(photos: 4)
    screenshot("805-the-photo-group-screen-says-no-number")
    app.backToSimilarPhotos.tap()
    app.assertTheTabs(toReview: [4], reviewed: [2])
    app.assertTheSubtitle("1 group to review")
    screenshot("806-done-moves-the-photo-group-from-the-number-to-review-to-the-reviewed-one")
    app.goToTheReviewedTab()
    app.assertTheSubtitle("1 group")
    screenshot("807-one-reviewed-group-is-in-the-singular")

    app.goToTheSimilarPhotosTab()
    app.openPhotoGroup(0, photos: 4)
    app.keepAll.tap()

    XCTAssertTrue(app.allPhotoGroupsReviewed.waitForExistence(timeout: 10))
    app.assertTheTabLists(photoGroupsOf: [])
    app.assertTheSubtitle(nil)
    screenshot("808-with-all-groups-reviewed-similar-photos-says-no-number")
    app.goToTheReviewedTab()
    app.assertTheTabLists(photoGroupsOf: [2, 4])
    app.assertTheSubtitle("2 groups")
    screenshot("809-keep-all-moves-the-photo-group-to-the-reviewed-number")

    app.openPhotoGroup(0, photos: 2)
    let notKept = try XCTUnwrap(
      app.gridPhotos.allElementsBoundByIndex.first { $0.keepMarks.count == 0 })
    notKept.keepToggle.tap()

    assertKeepers([0, 1], of: 2, in: app)
    app.assertThePhotoGroupScreenSaysNoNumberOfPhotoGroups(photos: 2)
    app.backToReviewed.tap()
    app.assertTheTabs(toReview: [2], reviewed: [4])
    app.assertTheSubtitle("1 group")
    app.goToTheSimilarPhotosTab()
    app.assertTheSubtitle("1 group to review")
    screenshot("810-a-toggle-of-keep-moves-the-photo-group-back-to-the-number-to-review")
  }

  /// The second launch, on the store of a Scan of the series Fixture, finds
  /// the copy of its first Photo gone, as where the User deleted it in Photos
  /// meanwhile, and the third finds it back, as where they recovered it.
  @MainActor
  func testAtLaunchTheNumberShowsAtOnceAndFollowsTheLibraryCheck() {
    let app = XCUIApplication.onStandIns(fixture: "series")
    app.launch()
    app.scanUntilItIsComplete(photos: 12)
    app.assertTheSubtitle("2 groups to review")
    app.terminate()
    app.readTheLibrary(takingSeconds: Self.readingPace)

    app.launchAgainOnItsStore(onFixture: "series-less-the-copy")

    XCTAssertTrue(app.checkingForChanges.waitForExistence(timeout: 10))
    app.assertTheSubtitle("2 groups to review")
    screenshot("811-at-launch-the-number-shows-at-once-while-the-app-checks-for-changes")
    XCTAssertTrue(app.checkingForChanges.exists, "the check ended before the screenshot")
    XCTAssertTrue(
      app.checkingForChanges.waitForNonExistence(timeout: TimeInterval(Self.readingPace * 3)))
    // The Photo Group of the first Photo is gone, as it is left with one.
    app.assertTheTabLists(photoGroupsOf: [4])
    app.assertTheSubtitle("1 group to review")
    screenshot("812-once-the-check-dropped-a-photo-group-the-number-follows")
    app.terminate()

    app.launchAgainOnItsStore(onFixture: "series")

    XCTAssertTrue(app.checkingForChanges.waitForExistence(timeout: 10))
    app.assertTheSubtitle("1 group to review")
    XCTAssertTrue(
      app.checkingForChanges.waitForNonExistence(timeout: TimeInterval(Self.readingPace * 3)))
    // The launch's Check analyzes the copy, new to the library again.
    app.assertTheSubtitle("2 groups to review", within: TimeInterval(Self.readingPace * 3))
    app.assertTheTabLists(photoGroupsOf: [2, 4])
    screenshot("813-once-the-check-added-a-photo-group-the-number-follows")
  }

  /// The reviewed-changing-before-deleting Fixture: the Deletion deletes
  /// the shots of the oldest reviewed Photo Group, and sends the newest back
  /// for review, as one of its Photos became a favorite right before it.
  @MainActor
  func testAfterADeletionPhotoGroupsDeletedFromLeaveTheReviewedNumberAndOneSentBackJoinsToReview() {
    let app = launchedOnTheReviewedPhotoGroups(fixture: "reviewed-changing-before-deleting")
    app.confirmTheDeletion()

    app.answer(app.standInsQuestion(toDelete: 2), with: "Delete")

    app.assertTheDeletionCameTo("2 Photos Deleted")
    app.doneWithTheDeletion.tap()
    XCTAssertTrue(app.doneWithTheDeletion.waitForNonExistence(timeout: 10))
    app.assertTheTabBar(selecting: .reviewed)
    app.assertTheTabLists(photoGroupsOf: [])
    app.assertTheSubtitle(nil)
    screenshot("814-after-a-deletion-the-groups-deleted-from-leave-the-reviewed-number")
    app.goToTheSimilarPhotosTab()
    app.assertTheTabLists(photoGroupsOf: [3, 3])
    app.assertTheSubtitle("2 groups to review")
    screenshot("815-after-a-deletion-the-group-sent-back-joins-the-number-to-review")
  }

  /// The small Fixture: twelve different Photos, of which a Scan forms no
  /// Photo Group.
  @MainActor
  func testBeforeTheFirstScanAndWithNoSimilarPhotosFoundNoTabSaysANumber() {
    let app = XCUIApplication.onStandIns(fixture: "small")
    app.launch()

    XCTAssertTrue(app.noSimilarPhotosYet.waitForExistence(timeout: 10))
    app.assertTheSubtitle(nil)
    screenshot("816-before-the-first-scan-similar-photos-says-no-number")
    app.goToTheReviewedTab()
    app.assertTheTabLists(photoGroupsOf: [])
    app.assertTheSubtitle(nil)
    screenshot("817-before-the-first-scan-the-reviewed-tab-says-no-number")

    app.goToTheSimilarPhotosTab()
    app.scanUntilItIsComplete(photos: 12)

    XCTAssertTrue(app.noSimilarPhotosFound.waitForExistence(timeout: 10))
    app.assertTheSubtitle(nil)
    screenshot("818-with-no-similar-photos-found-similar-photos-says-no-number")
  }

  /// As where the User took the app's Access away in Settings since the
  /// review of the reviewed Fixture, with a Photo Group to review and two
  /// reviewed.
  @MainActor
  func testWithoutAccessNoTabSaysANumber() {
    let app = launchedOnTheReviewedPhotoGroups()
    app.terminate()
    app.setLaunchArgument("--access", to: "denied")

    app.launchAgainOnItsStore()

    XCTAssertTrue(app.noAccessToPhotos.waitForExistence(timeout: 10))
    app.assertTheSubtitle(nil)
    screenshot("819-without-access-similar-photos-says-no-number")
    app.goToTheReviewedTab()
    XCTAssertTrue(app.noAccessToPhotos.waitForExistence(timeout: 10))
    app.assertTheSubtitle(nil)
    screenshot("820-without-access-the-reviewed-tab-says-no-number")
  }

  /// The copies-far-apart Fixture under limited Access, of which the User
  /// selects the second Photo and its two copies in the Stand-ins' picker.
  @MainActor
  func testUnderLimitedAccessTheNumberShowsAsWithFullAccess() {
    let app = XCUIApplication.onStandIns(fixture: "copies-far-apart", access: "limited")
    app.launch()
    let change = app.buttons["Change Selected Photos"]
    XCTAssertTrue(change.waitForExistence(timeout: 10))
    change.tap()
    XCTAssertTrue(app.navigationBars["Select Photos"].waitForExistence(timeout: 5))
    for photo in ["copies-far-apart-2", "copies-far-apart-copy-1", "copies-far-apart-copy-2"] {
      app.buttons[photo].tap()
      XCTAssertTrue(app.buttons[photo].isSelected, "\(photo) is not selected")
    }
    app.buttons["Done"].tap()

    app.scanUntilItIsComplete(photos: 3)

    app.assertTheTabLists(photoGroupsOf: [3])
    app.assertTheSubtitle("1 group to review")
    XCTAssertTrue(change.exists, "the Access is not limited")
    screenshot("821-under-limited-access-the-number-shows-as-with-full-access")
  }
}
