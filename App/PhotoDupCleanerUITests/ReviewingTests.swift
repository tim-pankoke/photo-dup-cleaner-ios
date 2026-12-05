import XCTest

// Reviewing the Photo Groups (spec 0002, Suggestion and Decisions), on the
// two Photo Groups of the series Fixture, newest first: its first Photo with
// its copy saved a month later, two Photos, of which the Suggestion keeps
// one, and the four shots of its series, of which it keeps one. A Photo
// Group reviewed leaves the Similar Photos tab for the Reviewed tab (spec
// 0003), where it can be opened and changed.
final class ReviewingTests: XCTestCase {
  override func setUp() {
    continueAfterFailure = false
  }

  @MainActor
  func testDoneConfirmsThePhotoGroupAndOpensTheNextOneToReview() {
    let app = launchedOnTheSeriesScanned()
    app.openPhotoGroup(0, photos: 2)
    XCTAssertTrue(app.keepAll.exists)

    app.done.tap()

    app.assertThePhotoGroupScreenShows(photos: 4)
    XCTAssertTrue(app.backToSimilarPhotos.exists)
    XCTAssertEqual(app.grid.keepMarks.count, 1)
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
    let app = launchedOnTheSeriesScanned()
    app.openPhotoGroup(1, photos: 4)
    XCTAssertEqual(app.grid.keepMarks.count, 1)

    app.keepAll.tap()

    // Past the last Photo Group, the first one left to review.
    app.assertThePhotoGroupScreenShows(photos: 2)
    XCTAssertTrue(app.backToSimilarPhotos.exists)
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
    let app = launchedOnTheSeriesScanned()
    app.openPhotoGroup(0, photos: 2)
    app.done.tap()
    app.assertThePhotoGroupScreenShows(photos: 4)
    app.backToSimilarPhotos.tap()
    app.goToTheReviewedTab()
    app.openPhotoGroup(0, photos: 2)
    let notKept = try XCTUnwrap(
      app.gridPhotos.allElementsBoundByIndex.first { $0.keepMarks.count == 0 })

    notKept.keepToggle.tap()

    assertKeepers([0, 1], of: 2, in: app)
    // Its screen stays open, on the Reviewed tab.
    app.assertThePhotoGroupScreenShows(photos: 2)
    XCTAssertTrue(app.backToReviewed.exists)
    XCTAssertTrue(app.reviewedTab.isSelected)
    screenshot("613-a-reviewed-photo-group-opens-from-the-reviewed-tab-and-its-keepers-change")
    app.backToReviewed.tap()
    app.assertTheTabLists([])
    XCTAssertTrue(app.reviewedTab.isSelected)
    app.goToTheSimilarPhotosTab()
    app.assertTheTabLists([2, 4])
    XCTAssertEqual(app.photoGroups.element(boundBy: 0).keepMarks.count, 2)
    screenshot("614-a-photo-group-changed-since-its-review-is-on-similar-photos-again")
  }

  /// The Similar Photos tab says so once no Photo Group is left to review,
  /// stays the tab selected, and its button opens the Reviewed tab.
  @MainActor
  func testOnceEveryPhotoGroupIsReviewedSimilarPhotosSaysAllGroupsReviewedAndGoesToReviewed() {
    let app = launchedOnTheSeriesScanned()
    app.openPhotoGroup(0, photos: 2)
    app.done.tap()
    app.assertThePhotoGroupScreenShows(photos: 4)

    app.done.tap()

    XCTAssertTrue(app.allPhotoGroupsReviewed.waitForExistence(timeout: 10))
    XCTAssertTrue(app.backToSimilarPhotos.waitForNonExistence(timeout: 10))
    XCTAssertTrue(app.goToReviewed.exists)
    app.assertTheTabLists([])
    app.assertTheTabBar(selecting: "Similar Photos")
    screenshot("615-once-every-photo-group-is-reviewed-similar-photos-says-all-groups-reviewed")

    app.goToReviewed.tap()

    XCTAssertTrue(app.reviewedTab.wait(for: \.isSelected, toEqual: true, timeout: 10))
    app.assertTheTabLists([2, 4])
    screenshot("700-go-to-reviewed-opens-the-reviewed-tab")
  }

  @MainActor
  func testReviewsAreKeptAfterANewLaunch() {
    let app = launchedOnTheSeriesScanned()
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

  // On the Reviewed tab, Done and Keep All review the Photo Group opened
  // there, and return to its list: the User came to correct that one alone
  // (spec 0003, user story 20).

  /// The User reviewed the series' Photo Group with Done, keeping the one
  /// shot its Suggestion keeps, and on the Reviewed tab marks one more of
  /// the shots in the first row of its grid, which makes it one to review,
  /// until Done reviews it again.
  @MainActor
  func testDoneOnAPhotoGroupOpenedFromTheReviewedTabReturnsToItsList() throws {
    let app = launchedOnTheSeriesScanned()
    app.openPhotoGroup(1, photos: 4)
    app.done.tap()
    app.assertThePhotoGroupScreenShows(photos: 2)
    app.backToSimilarPhotos.tap()
    app.goToTheReviewedTab()
    app.openPhotoGroup(0, photos: 4)
    let notKept = try XCTUnwrap(
      (0..<2).map { app.gridPhotos.element(boundBy: $0) }.first { $0.keepMarks.count == 0 })
    notKept.keepToggle.tap()
    XCTAssertTrue(notKept.keepMarks.firstMatch.waitForExistence(timeout: 10))

    app.done.tap()

    XCTAssertTrue(app.backToReviewed.waitForNonExistence(timeout: 10))
    XCTAssertTrue(app.navigationBars["Reviewed"].waitForExistence(timeout: 10))
    app.assertTheTabLists([4])
    XCTAssertEqual(app.photoGroups.element(boundBy: 0).keepMarks.count, 2)
    screenshot("701-done-on-a-photo-group-opened-from-the-reviewed-tab-returns-to-its-list")
    app.assertTheTabs(toReview: [2], reviewed: [4])
  }

  @MainActor
  func testKeepAllOnAPhotoGroupOpenedFromTheReviewedTabReturnsToItsList() {
    let app = launchedOnTheSeriesScanned()
    app.openPhotoGroup(1, photos: 4)
    app.done.tap()
    app.assertThePhotoGroupScreenShows(photos: 2)
    app.backToSimilarPhotos.tap()
    app.goToTheReviewedTab()
    app.openPhotoGroup(0, photos: 4)
    XCTAssertEqual(app.grid.keepMarks.count, 1)

    app.keepAll.tap()

    XCTAssertTrue(app.backToReviewed.waitForNonExistence(timeout: 10))
    XCTAssertTrue(app.navigationBars["Reviewed"].waitForExistence(timeout: 10))
    app.assertTheTabLists([4])
    XCTAssertEqual(app.photoGroups.element(boundBy: 0).keepMarks.count, 4)
    screenshot("702-keep-all-on-a-photo-group-opened-from-the-reviewed-tab-returns-to-its-list")
    app.assertTheTabs(toReview: [2], reviewed: [4])
  }

  /// The app launched on the Stand-ins with the series Fixture, once its
  /// Scan is complete, on the Similar Photos tab with its two Photo Groups,
  /// both to review, while the Reviewed tab lists none.
  @MainActor
  private func launchedOnTheSeriesScanned(
    file: StaticString = #filePath, line: UInt = #line
  ) -> XCUIApplication {
    let app = XCUIApplication.onStandIns(fixture: "series")
    app.launch()
    app.scanUntilItIsComplete(photos: 12, file: file, line: line)
    app.assertTheTabs(toReview: [2, 4], reviewed: [], file: file, line: line)
    app.assertTheTabBar(selecting: "Similar Photos", file: file, line: line)
    return app
  }
}
