import XCTest

// Reviewing the Photo Groups (spec 0002, Suggestion and Decisions), on the
// two Photo Groups of the series Fixture, newest first: its first Photo with
// its copy saved a month later, two Photos, of which the Suggestion keeps
// one, and the four shots of its series, of which it keeps one. A Photo
// Group reviewed leaves the Similar Photos tab for the Reviewed tab (spec
// 0003), where it can be opened and changed.
//
// Done and Keep All answer the User (spec 0006, Reviewing): each gives a
// success haptic, the next Photo Group to review slides in from the trailing
// edge in place of the one reviewed, or fades in under Reduce Motion, and
// where none is left the tab returns to its list. The haptic and the motion
// show in no screenshot: the tests check the screen each review ends on.
final class ReviewingTests: XCTestCase {
  override func setUp() {
    continueAfterFailure = false
  }

  @MainActor
  func testDoneConfirmsThePhotoGroupAndOpensTheNextOneToReview() {
    let app = XCUIApplication.launchedOnTheSeriesScanned()
    app.openPhotoGroup(0, photos: 2)
    XCTAssertTrue(app.keepAll.exists)

    app.done.tap()

    assertTheReviewOpenedTheNextPhotoGroup(of: 4, in: app)
    screenshot("610-done-opens-the-next-photo-group-to-review")
    app.backToSimilarPhotos.tap()
    app.assertTheTabs(toReview: [4], reviewed: [2])
    XCTAssertFalse(app.allPhotoGroupsReviewed.exists)
    app.goToTheReviewedTab()
    XCTAssertEqual(app.photoGroups.element(boundBy: 0).keepMarks.count, 1)
    screenshot("611-the-photo-group-reviewed-leaves-similar-photos-for-the-reviewed-tab")
  }

  @MainActor
  func testKeepAllKeepsEveryPhotoAndOpensTheNextOneToReview() {
    let app = XCUIApplication.launchedOnTheSeriesScanned()
    app.openPhotoGroup(1, photos: 4)
    XCTAssertEqual(app.grid.keepMarks.count, 1)

    app.keepAll.tap()

    // Past the last Photo Group, the first one left to review.
    assertTheReviewOpenedTheNextPhotoGroup(of: 2, in: app)
    screenshot("618-keep-all-opens-the-next-photo-group-to-review")
    // Its back button returns to the list, and not to the one reviewed.
    app.backToSimilarPhotos.tap()
    app.assertTheTabs(toReview: [2], reviewed: [4])
    app.goToTheReviewedTab()
    XCTAssertEqual(app.photoGroups.element(boundBy: 0).keepMarks.count, 4)
    app.openPhotoGroup(0, photos: 4)
    assertKeepers([0, 1, 2, 3], of: 4, in: app)
    screenshot("612-keep-all-keeps-every-photo-of-the-photo-group")
  }

  /// The User opens the reviewed Photo Group from the Reviewed tab, and marks
  /// the Photo that the Suggestion does not keep beside the one it keeps:
  /// the Photo Group is to review again, and its screen stays open.
  @MainActor
  func testAReviewedPhotoGroupOpensFromTheReviewedTabAndOnceChangedIsToReviewAgain() throws {
    let app = XCUIApplication.launchedOnTheSeriesScanned()
    app.openPhotoGroup(0, photos: 2)
    app.done.tap()
    app.assertThePhotoGroupScreenShows(photos: 4)
    app.backToSimilarPhotos.tap()
    app.goToTheReviewedTab()
    app.openPhotoGroup(0, photos: 2)

    try app.keepTheNewestPhotoNotKept()

    assertKeepers([0, 1], of: 2, in: app)
    // Its screen stays open, on the Reviewed tab.
    app.assertThePhotoGroupScreenShows(photos: 2)
    XCTAssertTrue(app.backToReviewed.exists)
    XCTAssertTrue(app.reviewedTab.isSelected)
    screenshot("613-a-reviewed-photo-group-opens-from-the-reviewed-tab-and-its-keepers-change")
    app.backToReviewed.tap()
    app.assertTheTabLists(photoGroupsOf: [])
    XCTAssertTrue(app.reviewedTab.isSelected)
    app.goToTheSimilarPhotosTab()
    app.assertTheTabLists(photoGroupsOf: [2, 4])
    XCTAssertEqual(app.photoGroups.element(boundBy: 0).keepMarks.count, 2)
    screenshot("614-a-photo-group-changed-since-its-review-is-on-similar-photos-again")
  }

  /// The Similar Photos tab says so once no Photo Group is left to review,
  /// stays the tab selected, and its button opens the Reviewed tab.
  @MainActor
  func testOnceEveryPhotoGroupIsReviewedSimilarPhotosSaysAllGroupsReviewedAndGoesToReviewed() {
    let app = XCUIApplication.launchedOnTheSeriesScanned()
    app.openPhotoGroup(0, photos: 2)
    app.done.tap()
    app.assertThePhotoGroupScreenShows(photos: 4)

    app.done.tap()

    assertTheReviewReturnedToTheSimilarPhotosList(in: app)
    XCTAssertTrue(app.goToReviewed.exists)
    screenshot("615-once-every-photo-group-is-reviewed-similar-photos-says-all-groups-reviewed")

    app.goToReviewed.tap()

    XCTAssertTrue(app.reviewedTab.wait(for: \.isSelected, toEqual: true, timeout: 10))
    app.assertTheTabLists(photoGroupsOf: [2, 4])
    screenshot("700-go-to-reviewed-opens-the-reviewed-tab")
  }

  /// Keep All on the last Photo Group to review returns to the list, as Done
  /// does, which says "All groups reviewed" and no number under its title.
  @MainActor
  func testKeepAllOnTheLastPhotoGroupToReviewReturnsToTheList() {
    let app = XCUIApplication.launchedOnTheSeriesScanned()
    app.openPhotoGroup(0, photos: 2)
    app.keepAll.tap()
    app.assertThePhotoGroupScreenShows(photos: 4)

    app.keepAll.tap()

    assertTheReviewReturnedToTheSimilarPhotosList(in: app)
    screenshot("619-keep-all-on-the-last-photo-group-to-review-returns-to-the-list")
    app.assertTheTabs(toReview: [], reviewed: [2, 4])
  }

  /// Under Reduce Motion, the next Photo Group fades in in place of sliding
  /// in, and the reviews end on the screens they end on without it: Done on
  /// the first Photo and its copy on the four shots of the series, and Keep
  /// All on those, the last to review, on the list.
  @MainActor
  func testUnderReduceMotionDoneAndKeepAllEndOnTheNextPhotoGroupAndThenOnTheList() {
    let app = XCUIApplication.launchedOnTheSeriesScanned(reducingMotion: true)
    app.openPhotoGroup(0, photos: 2)

    app.done.tap()

    assertTheReviewOpenedTheNextPhotoGroup(of: 4, in: app)
    screenshot("638-under-reduce-motion-done-opens-the-next-photo-group-to-review")

    app.keepAll.tap()

    assertTheReviewReturnedToTheSimilarPhotosList(in: app)
    screenshot("639-under-reduce-motion-keep-all-on-the-last-photo-group-returns-to-the-list")
    app.assertTheTabs(toReview: [], reviewed: [2, 4])
  }

  @MainActor
  func testReviewsAreKeptAfterANewLaunch() {
    let app = XCUIApplication.launchedOnTheSeriesScanned()
    app.openPhotoGroup(0, photos: 2)
    app.done.tap()
    app.assertThePhotoGroupScreenShows(photos: 4)
    app.terminate()

    app.launchAgainOnItsStore()

    app.assertTheTabs(toReview: [4], reviewed: [2])
    XCTAssertFalse(app.lookingThroughThePhotos.exists)
    screenshot("616-after-a-new-launch-the-tabs-show-the-reviews")
  }

  /// The series-changing-while-away Fixture loses the copy of its first
  /// Photo and the second shot of its series as the app leaves the
  /// foreground, as where the User deletes them in Photos meanwhile.
  @MainActor
  func testAReviewedPhotoGroupWhosePhotosChangedIsToReviewAgainWithTheSuggestion() {
    let app = XCUIApplication.onStandIns(fixture: "series-changing-while-away")
    app.launch()
    app.scanUntilItIsComplete(photos: 12)
    app.openPhotoGroup(1, photos: 4)
    app.keepAll.tap()
    app.assertThePhotoGroupScreenShows(photos: 2)
    app.done.tap()
    XCTAssertTrue(app.allPhotoGroupsReviewed.waitForExistence(timeout: 10))

    sendToTheBackground(app)
    app.activate()

    // The Photo Group of the first Photo is gone, as it is left with one
    // Photo, and the series' holds three shots, of which its Suggestion keeps
    // one, in place of all four that Keep All kept.
    app.assertTheTabs(toReview: [3], reviewed: [])
    let photoGroup = app.photoGroups.firstMatch
    assertPhotoGroup(photoGroup, photos: 3)
    XCTAssertTrue(photoGroup.changedSinceTheDecision.exists)
    XCTAssertEqual(photoGroup.keepMarks.count, 1)
    XCTAssertFalse(app.allPhotoGroupsReviewed.exists)
    screenshot("617-a-reviewed-photo-group-whose-photos-changed-is-to-review-again")
  }

  /// Asserts that Done or Keep All on a Photo Group opened from the Similar
  /// Photos tab opened the next one to review in its place: the Photo Group
  /// screen shows that many Photos, with the one Keeper of its Suggestion, as
  /// each Photo Group of the series Fixture has, and its back button leads to
  /// the tab's list.
  @MainActor
  private func assertTheReviewOpenedTheNextPhotoGroup(
    of photos: Int, in app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line
  ) {
    app.assertThePhotoGroupScreenShows(photos: photos, file: file, line: line)
    XCTAssertTrue(app.backToSimilarPhotos.exists, file: file, line: line)
    XCTAssertEqual(app.grid.keepMarks.count, 1, file: file, line: line)
  }

  /// Asserts that Done or Keep All on the last Photo Group to review, opened
  /// from the Similar Photos tab, returned to the tab's list, which says "All
  /// groups reviewed", lists none and says no number under its title, while
  /// the tab stays the one selected.
  @MainActor
  private func assertTheReviewReturnedToTheSimilarPhotosList(
    in app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line
  ) {
    XCTAssertTrue(
      app.allPhotoGroupsReviewed.waitForExistence(timeout: 10), file: file, line: line)
    XCTAssertTrue(
      app.backToSimilarPhotos.waitForNonExistence(timeout: 10), file: file, line: line)
    app.assertTheTabLists(photoGroupsOf: [], file: file, line: line)
    app.assertTheTabBar(selecting: .similarPhotos, file: file, line: line)
  }

  // On the Reviewed tab, Done and Keep All review the Photo Group opened
  // there, and return to its list: the User came to correct that one alone
  // (spec 0003, user story 20).

  /// The User makes one more of the shots a Keeper: the newest of those the
  /// Photo Group does not keep, in the first row of the grid, as it keeps one
  /// alone. That makes their Photo Group one to review, until Done reviews it
  /// again.
  @MainActor
  func testDoneOnAPhotoGroupOpenedFromTheReviewedTabReturnsToItsList() throws {
    let app = launchedOnTheShotsOpenedFromTheReviewedTab()
    try app.keepTheNewestPhotoNotKept()

    app.done.tap()

    assertTheReviewReturnedToTheReviewedList(in: app, keepers: 2)
    screenshot("701-done-on-a-photo-group-opened-from-the-reviewed-tab-returns-to-its-list")
  }

  @MainActor
  func testKeepAllOnAPhotoGroupOpenedFromTheReviewedTabReturnsToItsList() {
    let app = launchedOnTheShotsOpenedFromTheReviewedTab()

    app.keepAll.tap()

    assertTheReviewReturnedToTheReviewedList(in: app, keepers: 4)
    screenshot("702-keep-all-on-a-photo-group-opened-from-the-reviewed-tab-returns-to-its-list")
  }

  /// The app launched on the series Fixture once its Scan is complete
  /// (`XCUIApplication.launchedOnTheSeriesScanned()`), after Done on the
  /// Photo Group of the series' four shots reviewed it, keeping the one shot
  /// its Suggestion keeps, with that Photo Group open again on the Reviewed
  /// tab.
  @MainActor
  private func launchedOnTheShotsOpenedFromTheReviewedTab(
    file: StaticString = #filePath, line: UInt = #line
  ) -> XCUIApplication {
    let app = XCUIApplication.launchedOnTheSeriesScanned(file: file, line: line)
    app.openPhotoGroup(1, photos: 4, file: file, line: line)
    app.done.tap()
    app.assertThePhotoGroupScreenShows(photos: 2, file: file, line: line)
    app.backToSimilarPhotos.tap()
    app.goToTheReviewedTab(file: file, line: line)
    app.openPhotoGroup(0, photos: 4, file: file, line: line)
    XCTAssertEqual(app.grid.keepMarks.count, 1, file: file, line: line)
    return app
  }

  /// Asserts that Done or Keep All on the Photo Group of the series' shots,
  /// opened from the Reviewed tab
  /// (`launchedOnTheShotsOpenedFromTheReviewedTab()`), returned to the
  /// Reviewed tab's list, which lists that Photo Group alone, with that many
  /// Keep marks, while the Similar Photos tab lists that of the first Photo
  /// and its copy, still to review. It ends on the Reviewed tab's list.
  @MainActor
  private func assertTheReviewReturnedToTheReviewedList(
    in app: XCUIApplication, keepers: Int, file: StaticString = #filePath, line: UInt = #line
  ) {
    XCTAssertTrue(app.backToReviewed.waitForNonExistence(timeout: 10), file: file, line: line)
    XCTAssertTrue(
      app.navigationBar(of: .reviewed).waitForExistence(timeout: 10), file: file, line: line)
    app.assertTheTabLists(photoGroupsOf: [4], file: file, line: line)
    XCTAssertEqual(
      app.photoGroups.element(boundBy: 0).keepMarks.count, keepers, file: file, line: line)
    app.assertTheTabs(toReview: [2], reviewed: [4], file: file, line: line)
  }
}
