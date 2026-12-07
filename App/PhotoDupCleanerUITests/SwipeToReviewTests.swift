import XCTest

// Reviewing a Photo Group with a swipe on its row of the Similar Photos tab,
// without opening it (spec 0005, The swipe): to the left, "Done" at the
// row's trailing edge, which confirms the Keepers the row shows, and to the
// right, "Keep All" at its leading edge, which keeps all its Photos, each as
// on the Photo Group screen. A full swipe acts at once; a shorter one
// reveals the button, which acts on a tap. On the two Photo Groups of the
// series Fixture (`XCUIApplication.launchedOnTheSeriesScanned()`), newest
// first: its first Photo with its copy, of which the Suggestion keeps one,
// and the four shots of its series, of which it keeps one. The swipes while
// the app checks for changes or scans are in ListsWhileTheAppWorksTests.
//
// Each swipe that reviews, full or tapped, gives a success haptic (spec
// 0006, Reviewing), which shows in no screenshot: the tests check the list
// each ends on, with the number of Photo Groups under its title, which
// changes as it did before spec 0006, without rolling, since the navigation
// bar plays no transition on it (`TabNavigationStack`).
//
// VoiceOver offers a row's swipes as the row's actions, by the names their
// buttons show, which SwiftUI does for swipe actions: the tests read them as
// VoiceOver does (`actionsVoiceOverOffers()` in VoiceOverQueries.swift). No
// test has VoiceOver perform one, which the User checks on the iPhone
// (docs/setup.md, section 4).
final class SwipeToReviewTests: XCTestCase {
  override func setUp() {
    continueAfterFailure = false
  }

  @MainActor
  func testAFullSwipeToTheLeftIsDoneAtOnce() {
    let app = XCUIApplication.launchedOnTheSeriesScanned()

    app.photoGroups.element(boundBy: 0).swipeAllTheWay(.left)

    assertTheSwipeReviewedThePhotoGroup(
      of: 2, keeping: 1, leavingToReview: [4], in: app,
      screenshots: (
        "950-a-full-swipe-to-the-left-is-done-and-the-photo-group-leaves-similar-photos",
        "951-the-photo-group-done-by-a-full-swipe-shows-on-reviewed"
      ))
  }

  @MainActor
  func testAFullSwipeToTheRightIsKeepAllAtOnce() {
    let app = XCUIApplication.launchedOnTheSeriesScanned()

    app.photoGroups.element(boundBy: 1).swipeAllTheWay(.right)

    assertTheSwipeReviewedThePhotoGroup(
      of: 4, keeping: 4, leavingToReview: [2], in: app,
      screenshots: (
        "952-a-full-swipe-to-the-right-is-keep-all-and-the-photo-group-leaves-similar-photos",
        "953-the-photo-group-kept-all-by-a-full-swipe-shows-on-reviewed"
      ))
    // As Keep All on its screen keeps them.
    app.openPhotoGroup(0, photos: 4)
    assertKeepers([0, 1, 2, 3], of: 4, in: app)
  }

  /// Under Reduce Motion, a full swipe ends on the list it ends on without
  /// it, with the new number under the title.
  @MainActor
  func testUnderReduceMotionAFullSwipeEndsOnTheListWithTheNewNumber() {
    let app = XCUIApplication.launchedOnTheSeriesScanned(reducingMotion: true)

    app.photoGroups.element(boundBy: 0).swipeAllTheWay(.left)

    assertTheSwipeReviewedThePhotoGroup(
      of: 2, keeping: 1, leavingToReview: [4], in: app,
      screenshots: (
        "966-under-reduce-motion-a-full-swipe-ends-on-the-list-with-the-new-number",
        "975-under-reduce-motion-the-photo-group-done-by-a-full-swipe-shows-on-reviewed"
      ))
  }

  @MainActor
  func testAShorterSwipeToTheLeftRevealsDoneWhichActsOnATap() {
    let app = XCUIApplication.launchedOnTheSeriesScanned()

    app.photoGroups.element(boundBy: 0).swipePartOfTheWay(.left)

    XCTAssertTrue(app.doneBySwipe.waitForExistence(timeout: 10), "no Done")
    XCTAssertFalse(app.keepAllBySwipe.exists)
    app.assertTheTabLists(photoGroupsOf: [2, 4])
    screenshot("954-a-shorter-swipe-to-the-left-reveals-done")

    app.doneBySwipe.tap()

    assertTheSwipeReviewedThePhotoGroup(
      of: 2, keeping: 1, leavingToReview: [4], in: app,
      screenshots: (
        "955-a-tap-on-done-revealed-by-a-swipe-and-the-photo-group-leaves-similar-photos",
        "956-the-photo-group-done-by-a-tap-on-the-swipes-done-shows-on-reviewed"
      ))
  }

  @MainActor
  func testAShorterSwipeToTheRightRevealsKeepAllWhichActsOnATap() {
    let app = XCUIApplication.launchedOnTheSeriesScanned()

    app.photoGroups.element(boundBy: 1).swipePartOfTheWay(.right)

    XCTAssertTrue(app.keepAllBySwipe.waitForExistence(timeout: 10), "no Keep All")
    XCTAssertFalse(app.doneBySwipe.exists)
    app.assertTheTabLists(photoGroupsOf: [2, 4])
    screenshot("957-a-shorter-swipe-to-the-right-reveals-keep-all")

    app.keepAllBySwipe.tap()

    assertTheSwipeReviewedThePhotoGroup(
      of: 4, keeping: 4, leavingToReview: [2], in: app,
      screenshots: (
        "958-a-tap-on-keep-all-revealed-by-a-swipe-and-the-photo-group-leaves-similar-photos",
        "959-the-photo-group-kept-all-by-a-tap-on-the-swipes-keep-all-shows-on-reviewed"
      ))
  }

  /// VoiceOver offers the swipes of each row of the Similar Photos tab as
  /// the row's actions, "Done" and "Keep All", which the User finds with a
  /// swipe up or down on the row; and none on the row of the Reviewed tab,
  /// of the Photo Group done by a swipe, as the row has no swipe.
  @MainActor
  func testVoiceOverOffersDoneAndKeepAllAsActionsOfEachRowOfSimilarPhotos() throws {
    let app = XCUIApplication.launchedOnTheSeriesScanned()

    let rows = app.photoGroups.allElementsBoundByIndex
    XCTAssertEqual(rows.count, 2)
    for row in rows {
      XCTAssertEqual(try row.actionsVoiceOverOffers().sorted(), ["Done", "Keep All"])
    }
    screenshot("971-voiceover-offers-done-and-keep-all-as-actions-of-each-row-of-similar-photos")

    app.photoGroups.element(boundBy: 0).swipeAllTheWay(.left)
    app.goToTheReviewedTab()
    app.assertTheTabLists(photoGroupsOf: [2])
    XCTAssertEqual(try app.photoGroups.element(boundBy: 0).actionsVoiceOverOffers(), [])
    screenshot("972-voiceover-offers-no-action-on-a-row-of-reviewed")
  }

  /// The User opens the Photo Group of the first Photo and its copy, marks
  /// the Photo its Suggestion does not keep beside the one it keeps, and
  /// returns to the list, where the row shows both kept, still to review. A
  /// swipe to the left confirms both, as the row shows them, and not the
  /// Suggestion's one.
  @MainActor
  func testDoneByASwipeConfirmsTheKeepersTheUserChose() throws {
    let app = XCUIApplication.launchedOnTheSeriesScanned()
    app.openPhotoGroup(0, photos: 2)
    try app.keepTheNewestPhotoNotKept()
    assertKeepers([0, 1], of: 2, in: app)
    app.backToSimilarPhotos.tap()
    app.assertTheTabLists(photoGroupsOf: [2, 4])
    XCTAssertEqual(app.photoGroups.element(boundBy: 0).keepMarks.count, 2)

    app.photoGroups.element(boundBy: 0).swipeAllTheWay(.left)

    assertTheSwipeReviewedThePhotoGroup(
      of: 2, keeping: 2, leavingToReview: [4], in: app,
      screenshots: (
        "960-done-by-a-swipe-on-a-photo-group-with-a-keep-toggled",
        "961-the-reviewed-tab-shows-the-keepers-the-user-chose-before-the-swipe"
      ))
    app.openPhotoGroup(0, photos: 2)
    assertKeepers([0, 1], of: 2, in: app)
  }

  /// The User opens the Photo Group a swipe reviewed from the Reviewed tab,
  /// and marks the Photo it does not keep beside the one it keeps: it is to
  /// review again, as any reviewed Photo Group changed there.
  @MainActor
  func testAPhotoGroupReviewedByASwipeOpensFromTheReviewedTabAndChanges() throws {
    let app = XCUIApplication.launchedOnTheSeriesScanned()
    app.photoGroups.element(boundBy: 0).swipeAllTheWay(.left)
    app.assertTheTabs(toReview: [4], reviewed: [2])
    app.goToTheReviewedTab()
    app.openPhotoGroup(0, photos: 2)

    try app.keepTheNewestPhotoNotKept()

    assertKeepers([0, 1], of: 2, in: app)
    screenshot("962-a-photo-group-reviewed-by-a-swipe-opens-from-reviewed-and-changes")
    app.backToReviewed.tap()
    app.assertTheTabs(toReview: [2, 4], reviewed: [])
  }

  /// Done by a swipe on the first Photo Group, and Keep All on the second,
  /// the last to review: the Similar Photos tab says "All groups reviewed",
  /// as after Done or Keep All on the last one's screen.
  @MainActor
  func testASwipeOnTheLastPhotoGroupToReviewLeavesAllGroupsReviewed() {
    let app = XCUIApplication.launchedOnTheSeriesScanned()
    app.photoGroups.element(boundBy: 0).swipeAllTheWay(.left)
    app.assertTheTabLists(photoGroupsOf: [4])

    app.photoGroups.element(boundBy: 0).swipeAllTheWay(.right)

    XCTAssertTrue(app.allPhotoGroupsReviewed.waitForExistence(timeout: 10))
    XCTAssertTrue(app.goToReviewed.exists)
    app.assertTheTabLists(photoGroupsOf: [])
    screenshot("963-a-swipe-on-the-last-photo-group-to-review-leaves-all-groups-reviewed")
    app.goToReviewed.tap()
    XCTAssertTrue(app.reviewedTab.wait(for: \.isSelected, toEqual: true, timeout: 10))
    app.assertTheTabLists(photoGroupsOf: [2, 4])
  }

  /// A swipe reviews, and deletes nothing: the Photo Group of the first
  /// Photo and its copy, done by a swipe, shows both its Photos on the
  /// Reviewed tab, of which the Delete button counts the one it does not
  /// keep, until a tap on it, its summary and the question to delete; no
  /// question to delete shows; and the library still holds every Photo of
  /// the Fixture, as the Scan's count says.
  @MainActor
  func testASwipeDeletesNothing() {
    let app = XCUIApplication.launchedOnTheSeriesScanned()

    app.photoGroups.element(boundBy: 0).swipeAllTheWay(.left)

    app.assertTheTabLists(photoGroupsOf: [4])
    XCTAssertTrue(app.photosChecked("12", of: 12).exists, "the library lost a Photo")
    app.assertTheDeleteButtonDeletes(photos: 1)
    app.assertTheTabLists(photoGroupsOf: [2])
    assertPhotoGroup(app.photoGroups.element(boundBy: 0), photos: 2)
    XCTAssertFalse(app.standInsQuestionToDelete.exists, "a question to delete")
    screenshot("964-a-swipe-deletes-nothing-the-delete-button-counts-the-photo-to-delete")
  }

  /// The rows of the Reviewed tab have no swipe: on the row of the first
  /// Photo and its copy, done by a swipe, the full swipe to the left that is
  /// Done on the Similar Photos tab, and the one to the right that is Keep
  /// All there, each reveal no button and review nothing again. The row
  /// stays as it was, with the one Keeper it had, its Suggestion's, and not
  /// the two of Keep All.
  @MainActor
  func testTheRowsOfTheReviewedTabHaveNoSwipe() {
    let app = XCUIApplication.launchedOnTheSeriesScanned()
    app.photoGroups.element(boundBy: 0).swipeAllTheWay(.left)
    app.goToTheReviewedTab()
    app.assertTheTabLists(photoGroupsOf: [2])

    for direction in [SwipeDirection.left, .right] {
      app.photoGroups.element(boundBy: 0).swipeAllTheWay(direction)

      // Time for a button, or a review, to show, as they do on the Similar
      // Photos tab.
      XCTAssertFalse(app.doneBySwipe.waitForExistence(timeout: 2), "a Done on the Reviewed tab")
      XCTAssertFalse(app.keepAllBySwipe.exists, "a Keep All on the Reviewed tab")
      app.assertTheTabLists(photoGroupsOf: [2])
      XCTAssertEqual(app.photoGroups.element(boundBy: 0).keepMarks.count, 1)
    }
    screenshot("965-full-swipes-on-a-row-of-the-reviewed-tab-reveal-no-button-and-review-nothing")
    app.assertTheTabs(toReview: [4], reviewed: [2])
  }

  /// Asserts that a swipe, or a tap on the button it revealed, reviewed the
  /// Photo Group of that many Photos without opening it: the Similar Photos
  /// tab lists those given alone, with the number under its title, and
  /// keeps the first screenshot named; the Reviewed tab lists the Photo
  /// Group reviewed, with that many Keep marks and its number, and keeps the
  /// second. It ends on the Reviewed tab.
  @MainActor
  private func assertTheSwipeReviewedThePhotoGroup(
    of photos: Int, keeping keepers: Int, leavingToReview toReview: [Int],
    in app: XCUIApplication, screenshots names: (similarPhotos: String, reviewed: String),
    file: StaticString = #filePath, line: UInt = #line
  ) {
    app.assertTheTabLists(photoGroupsOf: toReview, file: file, line: line)
    XCTAssertFalse(
      app.backToSimilarPhotos.exists, "the swipe opened the Photo Group", file: file, line: line)
    XCTAssertFalse(app.doneBySwipe.exists, file: file, line: line)
    XCTAssertFalse(app.keepAllBySwipe.exists, file: file, line: line)
    screenshot(names.similarPhotos)
    app.goToTheReviewedTab(file: file, line: line)
    app.assertTheTabLists(photoGroupsOf: [photos], file: file, line: line)
    XCTAssertEqual(
      app.photoGroups.element(boundBy: 0).keepMarks.count, keepers, file: file, line: line)
    screenshot(names.reviewed)
  }
}
