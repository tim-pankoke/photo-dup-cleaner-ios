import XCTest

// The Celebration of the last review (spec 0006, The Celebrations), on the
// Stand-ins: right after Done, Keep All or a swipe reviews the last Photo
// Group to review, "All groups reviewed" on the Similar Photos tab becomes
// the Celebration: the burst, in the yellow of the Celebrations around a
// disc with its dark checkmark, the title, and how many Photo Groups the
// Reviewed tab lists, in large rounded numbers, over "groups on the Reviewed
// tab", with "Go to Reviewed" under it; VoiceOver reads the title, and the
// count with its words, as one (`assertTheCelebration(reviewedPhotoGroups:in:)`).
// Each screen in light and in dark, the device's appearance set by the test
// (`inLightAndDark(_:_:)`). The burst plays once, right after the review,
// and shows still on a later visit, on a relaunch and under Reduce Motion:
// its motion shows in no screenshot, each of which shows the burst as it
// ends, and the review of the ticket checks it (spec 0006, Testing
// Decisions).
final class CelebrationsTests: XCTestCase {
  override func setUp() {
    continueAfterFailure = false
  }

  @MainActor
  func testDoneOnTheLastPhotoGroupToReviewEndsOnTheCelebration() {
    let app = XCUIApplication.launchedOnTheSeriesScanned()

    reviewBothWithDone(in: app)

    assertTheCelebration(reviewedPhotoGroups: 2, in: app)
    inLightAndDark { appearance in
      assertShowsTheBurst(in: appearance, in: app)
      screenshot(
        "1100-done-on-the-last-photo-group-to-review-ends-on-the-celebration", in: appearance)
    }
  }

  /// Keep All on the one Photo Group of the copies-far-apart Fixture: the
  /// Reviewed tab lists one, "group" in the singular.
  @MainActor
  func testKeepAllOnTheOnlyPhotoGroupCelebratesOneGroup() {
    let app = XCUIApplication.launchedOnThePhotoGroupOfTheCopies()

    app.keepAll.tap()

    assertTheCelebration(reviewedPhotoGroups: 1, in: app)
    inLightAndDark { appearance in
      assertShowsTheBurst(in: appearance, in: app)
      screenshot("1101-keep-all-on-the-only-photo-group-celebrates-one-group", in: appearance)
    }
  }

  /// Done by a swipe on the series Fixture's first row, and Keep All by a
  /// swipe on the last to review; then the User goes to the Reviewed tab
  /// with "Go to Reviewed", and back to the Similar Photos tab.
  @MainActor
  func testASwipeOnTheLastRowToReviewEndsOnTheCelebrationWhichShowsStillOnALaterVisit() {
    let app = XCUIApplication.launchedOnTheSeriesScanned()
    app.photoGroups.element(boundBy: 0).swipeAllTheWay(.left)
    app.assertTheTabLists(photoGroupsOf: [4])

    app.photoGroups.element(boundBy: 0).swipeAllTheWay(.right)

    assertTheCelebration(reviewedPhotoGroups: 2, in: app)
    inLightAndDark { appearance in
      assertShowsTheBurst(in: appearance, in: app)
      screenshot("1102-a-swipe-on-the-last-row-to-review-ends-on-the-celebration", in: appearance)
    }

    app.goToReviewed.tap()
    XCTAssertTrue(app.reviewedTab.wait(for: \.isSelected, toEqual: true, timeout: 10))
    app.goToTheSimilarPhotosTab()

    assertTheCelebration(reviewedPhotoGroups: 2, in: app)
    inLightAndDark { appearance in
      assertShowsTheBurst(in: appearance, in: app)
      screenshot("1103-on-a-later-visit-the-celebration-shows-still", in: appearance)
    }
  }

  /// The User reviewed both Photo Groups of the series Fixture at the
  /// default text size, and launches the app again on its store, at that
  /// size and then at a larger one, the largest short of the accessibility
  /// sizes: the title, the count and its words grow with it, each as a line
  /// of its text style does, the count as one of the large title; the burst
  /// keeps its size.
  @MainActor
  func testOnARelaunchTheCelebrationShowsStillAndItsCountFollowsTheTextSize() {
    let app = XCUIApplication.onStandIns(fixture: "series")
    app.setTextSize(.large)
    app.launch()
    app.scanUntilItIsComplete(photos: 12)
    reviewBothWithDone(in: app)
    assertTheCelebration(reviewedPhotoGroups: 2, in: app)
    app.terminate()

    app.launchAgainOnItsStore()

    assertTheCelebration(reviewedPhotoGroups: 2, in: app)
    let heightAtTheDefaultSize = app.allPhotoGroupsReviewed.frame.height
    inLightAndDark { appearance in
      assertShowsTheBurst(in: appearance, in: app)
      screenshot("1104-on-a-relaunch-the-celebration-shows-still", in: appearance)
    }

    app.terminate()
    app.setTextSize(.extraExtraExtraLarge)
    app.launchAgainOnItsStore()

    assertTheCelebration(reviewedPhotoGroups: 2, in: app)
    let grown = [UIFont.TextStyle.body, .largeTitle, .subheadline].map { style in
      lineHeight(of: style, at: .extraExtraExtraLarge) - lineHeight(of: style, at: .large)
    }.reduce(0, +)
    XCTAssertEqual(
      app.allPhotoGroupsReviewed.frame.height - heightAtTheDefaultSize, grown, accuracy: 3,
      "the Celebration does not grow with the text size")
    inLightAndDark { appearance in
      assertShowsTheBurst(in: appearance, in: app)
      screenshot("1105-at-a-larger-text-size-the-celebrations-count-grows", in: appearance)
    }
  }

  @MainActor
  func testUnderReduceMotionTheCelebrationShowsStill() {
    let app = XCUIApplication.launchedOnTheSeriesScanned(reducingMotion: true)

    reviewBothWithDone(in: app)

    assertTheCelebration(reviewedPhotoGroups: 2, in: app)
    inLightAndDark { appearance in
      assertShowsTheBurst(in: appearance, in: app)
      screenshot("1106-under-reduce-motion-the-celebration-shows-still", in: appearance)
    }
  }

  /// Reviews both Photo Groups of the series Fixture, both to review, with
  /// Done on their screens: on that of its first Photo and its copy, which
  /// opens that of its four shots, the last to review, whose Done returns to
  /// the list.
  @MainActor
  private func reviewBothWithDone(
    in app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line
  ) {
    app.openPhotoGroup(0, photos: 2, file: file, line: line)
    app.done.tap()
    app.assertThePhotoGroupScreenShows(photos: 4, file: file, line: line)
    app.done.tap()
  }

  /// Asserts that the app ends on the Similar Photos tab's list, selected,
  /// with the Celebration of the last review: "All groups reviewed", which
  /// VoiceOver reads with how many Photo Groups the Reviewed tab lists, as
  /// given, at least one, in the words the Reviewed tab says it under its
  /// title, "2 groups", "1 group" for one, above "Go to Reviewed"; while the
  /// tab lists no Photo Group, and says no number under its title.
  @MainActor
  private func assertTheCelebration(
    reviewedPhotoGroups: Int, in app: XCUIApplication, file: StaticString = #filePath,
    line: UInt = #line
  ) {
    XCTAssertTrue(
      app.allPhotoGroupsReviewed.waitForExistence(timeout: 10), "no Celebration", file: file,
      line: line)
    XCTAssertTrue(
      app.backToSimilarPhotos.waitForNonExistence(timeout: 10), file: file, line: line)
    // Where it is given none, which the Celebration never counts, no label
    // matches.
    let groups = PhotoGroupsTab.reviewed.subtitle(listing: reviewedPhotoGroups) ?? "no group"
    XCTAssertEqual(
      app.allPhotoGroupsReviewed.label, "All groups reviewed, \(groups) on the Reviewed tab",
      file: file, line: line)
    XCTAssertTrue(app.goToReviewed.exists, "no Go to Reviewed", file: file, line: line)
    app.assertTheTabLists(photoGroupsOf: [], file: file, line: line)
    app.assertTheTabBar(selecting: .similarPhotos, file: file, line: line)
  }

  /// Asserts that "All groups reviewed" shows the burst of the Celebration
  /// in the appearance given: its rays and its disc in the yellow of the
  /// Celebrations, in at least 3 % of what it covers, and the dark checkmark
  /// on the disc. Its count and its words are those of
  /// `assertTheCelebration(reviewedPhotoGroups:in:)`.
  @MainActor
  private func assertShowsTheBurst(
    in appearance: XCUIDevice.Appearance, in app: XCUIApplication,
    file: StaticString = #filePath, line: UInt = #line
  ) {
    assertShows(
      .celebration, in: appearance, on: app.allPhotoGroupsReviewed, atLeast: 0.03, file: file,
      line: line)
    assertShows(
      .labelOnCelebration, in: appearance, on: app.allPhotoGroupsReviewed, atLeast: 0.001,
      file: file, line: line)
  }
}
