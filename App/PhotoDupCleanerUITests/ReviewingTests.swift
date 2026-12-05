import XCTest

// Reviewing the Photo Groups (spec 0002, Suggestion and Decisions), on the
// two Photo Groups of the series Fixture, newest first: its first Photo with
// its copy saved a month later, two Photos, of which the Suggestion keeps
// one, and the four shots of its series, of which it keeps one.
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
    XCTAssertEqual(app.grid.keepMarks.count, 1)
    screenshot("610-done-opens-the-next-photo-group-to-review")
    app.backToSimilarPhotos.tap()
    app.assertTheList(toReview: [4], reviewed: [2])
    XCTAssertEqual(app.photoGroups.element(boundBy: 1).keepMarks.count, 1)
    XCTAssertFalse(app.allPhotoGroupsReviewed.exists)
    screenshot(
      "611-the-list-shows-the-photo-groups-to-review-first-and-the-reviewed-ones-at-its-end")
  }

  @MainActor
  func testKeepAllKeepsEveryPhotoAndOpensTheNextOneToReview() {
    let app = launchedOnTheSeriesScanned()
    app.openPhotoGroup(1, photos: 4)
    XCTAssertEqual(app.grid.keepMarks.count, 1)

    app.keepAll.tap()

    // Past the last Photo Group, the first one left to review.
    app.assertThePhotoGroupScreenShows(photos: 2)
    app.backToSimilarPhotos.tap()
    app.assertTheList(toReview: [2], reviewed: [4])
    XCTAssertEqual(app.photoGroups.element(boundBy: 1).keepMarks.count, 4)
    app.openPhotoGroup(1, photos: 4)
    assertKeepers([0, 1, 2, 3], of: 4, in: app)
    screenshot("612-keep-all-keeps-every-photo-of-the-photo-group")
  }

  /// The User marks the Photo that the Suggestion does not keep beside the
  /// one it keeps.
  @MainActor
  func testAReviewedPhotoGroupOpensAndOnceChangedIsToReviewAgain() throws {
    let app = launchedOnTheSeriesScanned()
    app.openPhotoGroup(0, photos: 2)
    app.done.tap()
    app.assertThePhotoGroupScreenShows(photos: 4)
    app.backToSimilarPhotos.tap()
    app.assertTheList(toReview: [4], reviewed: [2])

    app.openPhotoGroup(1, photos: 2)
    let notKept = try XCTUnwrap(
      app.gridPhotos.allElementsBoundByIndex.first { $0.keepMarks.count == 0 })
    notKept.keepToggle.tap()

    assertKeepers([0, 1], of: 2, in: app)
    screenshot("613-a-reviewed-photo-group-opens-and-its-keepers-change")
    app.backToSimilarPhotos.tap()
    app.assertTheList(toReview: [2, 4], reviewed: [])
    XCTAssertEqual(app.photoGroups.element(boundBy: 0).keepMarks.count, 2)
    screenshot("614-a-photo-group-changed-since-its-review-is-to-review-again")
  }

  @MainActor
  func testOnceEveryPhotoGroupIsReviewedTheListSaysAllGroupsReviewed() {
    let app = launchedOnTheSeriesScanned()
    app.openPhotoGroup(0, photos: 2)
    app.done.tap()
    app.assertThePhotoGroupScreenShows(photos: 4)

    app.done.tap()

    XCTAssertTrue(app.allPhotoGroupsReviewed.waitForExistence(timeout: 10))
    XCTAssertTrue(app.backToSimilarPhotos.waitForNonExistence(timeout: 10))
    app.assertTheList(toReview: [], reviewed: [2, 4])
    screenshot("615-once-every-photo-group-is-reviewed-the-list-says-all-groups-reviewed")
  }

  @MainActor
  func testReviewsAreKeptAfterANewLaunch() {
    let app = launchedOnTheSeriesScanned()
    app.openPhotoGroup(0, photos: 2)
    app.done.tap()
    app.assertThePhotoGroupScreenShows(photos: 4)
    app.terminate()

    app.launchAgainOnItsStore()

    app.assertTheList(toReview: [4], reviewed: [2])
    XCTAssertFalse(app.lookingThroughThePhotos.exists)
    screenshot("616-after-a-new-launch-the-list-shows-the-reviews")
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
    app.assertTheList(toReview: [3], reviewed: [])
    let photoGroup = app.photoGroups.firstMatch
    assertPhotoGroup(photoGroup, photos: 3)
    XCTAssertTrue(photoGroup.changedSinceTheDecision.exists)
    XCTAssertEqual(photoGroup.keepMarks.count, 1)
    XCTAssertFalse(app.allPhotoGroupsReviewed.exists)
    screenshot("617-a-reviewed-photo-group-whose-photos-changed-is-to-review-again")
  }

  /// The app launched on the Stand-ins with the series Fixture, once its
  /// Scan is complete, on the list of its two Photo Groups, both to review.
  @MainActor
  private func launchedOnTheSeriesScanned(
    file: StaticString = #filePath, line: UInt = #line
  ) -> XCUIApplication {
    let app = XCUIApplication.onStandIns(fixture: "series")
    app.launch()
    app.scanUntilItIsComplete(photos: 12, file: file, line: line)
    app.assertTheList(toReview: [2, 4], reviewed: [], file: file, line: line)
    return app
  }
}
