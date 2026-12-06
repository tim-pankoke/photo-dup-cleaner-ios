import XCTest

/// The tabs while the app checks the library, at launch and on a return to
/// the app, and while a Scan runs (spec 0004): the store reads and saves away
/// from the main thread, so the lists scroll, a Photo Group opens and
/// changes, and the tabs switch, while the screens say what they said
/// before. On the many-photo-groups Fixture: sixteen Photo Groups of a Photo
/// and its copy, each of another day, of which the User reviewed the eight
/// oldest, so each tab lists eight, more than the screen holds, and a new
/// Photo in none.
final class ListsWhileTheAppWorksTests: XCTestCase {
  /// How many seconds the Stand-ins take to hand out their Photos where a
  /// test works on the lists while the app checks the library: long enough
  /// to scroll, open a Photo Group and change it, on a slow runner too.
  private static let readingPace = 30

  /// The Photo Groups the tests look for, by the number of the Photo of
  /// each: the newest to review, of the sixteenth Photo, first on the
  /// Similar Photos tab; the oldest to review, of the ninth, last there; the
  /// newest reviewed, of the eighth, first on the Reviewed tab; and the
  /// oldest reviewed, of the first, last there.
  private static let newestToReview = 16
  private static let oldestToReview = 9
  private static let newestReviewed = 8
  private static let oldestReviewed = 1

  override func setUp() {
    continueAfterFailure = false
  }

  @MainActor
  func testWhileTheAppChecksForChangesTheSimilarPhotosListScrollsAndAPhotoGroupOpensAndChanges()
    throws
  {
    let app = launchedAgainWhileItChecksForChanges()
    let list = app.collectionViews.firstMatch

    try scrollDownToTheOldestToReviewAndOpenAndChangeIt(
      in: app,
      screenshots: (
        "830-while-the-app-checks-for-changes-the-similar-photos-list-scrolls",
        "831-while-the-app-checks-for-changes-a-photo-group-opens-and-changes"
      ))

    app.backToSimilarPhotos.tap()
    list.scrollUp(to: app.checkingForChanges)
    app.assertTheSubtitle("8 groups to review")
    XCTAssertTrue(
      app.checkingForChanges.waitForNonExistence(timeout: TimeInterval(Self.readingPace * 3)))
    app.assertTheSubtitle("8 groups to review")
    XCTAssertTrue(app.findSimilarPhotos.exists)
  }

  /// At launch, the User looks through the Reviewed tab while the app
  /// checks; once it is done, they leave the app and return to it, and look
  /// through the Similar Photos tab while it checks again.
  @MainActor
  func testWhileTheAppChecksForChangesAtLaunchAndOnAReturnTheTabsSwitchAndTheListsScroll() throws {
    let app = launchedAgainWhileItChecksForChanges()

    app.goToTheReviewedTab()

    app.assertTheSubtitle("8 groups")
    XCTAssertTrue(app.deletingWaitsForTheCheck.waitForExistence(timeout: 10))
    scrollDownToTheOldestReviewed(in: app)
    screenshot("832-while-the-app-checks-for-changes-the-reviewed-list-scrolls")
    XCTAssertTrue(app.deletingWaitsForTheCheck.exists, "the check ended before the screenshot")
    app.goToTheSimilarPhotosTab()
    XCTAssertTrue(app.checkingForChanges.exists, "the check ended before the tabs switched back")
    app.assertTheSubtitle("8 groups to review")
    XCTAssertTrue(
      app.checkingForChanges.waitForNonExistence(timeout: TimeInterval(Self.readingPace * 3)))

    sendToTheBackground(app)
    app.activate()

    XCTAssertTrue(app.checkingForChanges.waitForExistence(timeout: 10))
    try scrollDownToTheOldestToReviewAndOpenAndChangeIt(
      in: app,
      screenshots: (
        "836-on-a-return-while-the-app-checks-for-changes-the-similar-photos-list-scrolls",
        "837-on-a-return-while-the-app-checks-for-changes-a-photo-group-opens-and-changes"
      ))
    app.backToSimilarPhotos.tap()
    app.collectionViews.firstMatch.scrollUp(to: app.checkingForChanges)
    app.assertTheSubtitle("8 groups to review")
  }

  /// The User cancelled the first Scan once it was done with every Photo
  /// but the new one, so that the Photo Groups of the others show, partial,
  /// while the next Scan runs, held before the new Photo: after a complete
  /// one, the launch's Check would analyze the new Photo, and a Scan started
  /// meanwhile would end the hold as it takes the Check's place.
  @MainActor
  func testWhileAScanRunsTheListsScrollAPhotoGroupOpensAndChangesAndTheTabsSwitch() throws {
    let app = XCUIApplication.onStandIns(fixture: "many-photo-groups", holdingTheScanAfter: 32)
    app.launch()
    app.startAScanAndCancelIt(heldAfter: 32, of: 33)
    app.terminate()
    app.launchAgainOnItsStore()
    XCTAssertTrue(app.checkingForChanges.waitForNonExistence(timeout: 30))

    app.startAHeldScan(heldAfter: 32, of: 33)

    XCTAssertTrue(app.lookingThroughThePhotos.exists)
    app.assertTheSubtitle("8 groups to review")
    try scrollDownToTheOldestToReviewAndOpenAndChangeIt(
      in: app,
      screenshots: (
        "833-while-a-scan-runs-the-similar-photos-list-scrolls",
        "834-while-a-scan-runs-a-photo-group-opens-and-changes"
      ))
    app.backToSimilarPhotos.tap()
    app.goToTheReviewedTab()
    app.assertTheSubtitle("8 groups")
    XCTAssertTrue(app.deletingWaitsForTheScan.waitForExistence(timeout: 10))
    scrollDownToTheOldestReviewed(in: app)
    screenshot("835-while-a-scan-runs-the-tabs-switch-and-the-reviewed-list-scrolls")
    app.goToTheSimilarPhotosTab()
    app.collectionViews.firstMatch.scrollUp(to: app.lookingThroughThePhotos)
    XCTAssertTrue(app.photosChecked("32", of: 33).exists, "the Scan is no longer held")
    app.assertTheSubtitle("8 groups to review")
  }

  /// The app launched on the many-photo-groups Fixture after a complete Scan of
  /// it, again on its store, while it checks the library, which the
  /// Stand-ins hold up `readingPace` seconds, on the Similar Photos tab,
  /// which says "Checking for changes…" and that eight Photo Groups are to
  /// review.
  @MainActor
  private func launchedAgainWhileItChecksForChanges(
    file: StaticString = #filePath, line: UInt = #line
  ) -> XCUIApplication {
    let app = XCUIApplication.onStandIns(fixture: "many-photo-groups")
    app.launch()
    app.scanUntilItIsComplete(photos: 33, file: file, line: line)
    app.assertTheSubtitle("8 groups to review", file: file, line: line)
    app.terminate()
    app.readTheLibrary(takingSeconds: Self.readingPace)
    app.launchAgainOnItsStore()
    XCTAssertTrue(
      app.checkingForChanges.waitForExistence(timeout: 10), "the app does not check for changes",
      file: file, line: line)
    app.assertTheSubtitle("8 groups to review", file: file, line: line)
    return app
  }

  /// On the Similar Photos tab, scrolls its list down to the oldest Photo
  /// Group to review, past the screen's edge, as the User does, where the
  /// newest leaves the screen, keeping the first screenshot named; opens it,
  /// and marks the Photo its Suggestion does not keep as a Keeper too,
  /// keeping the second.
  @MainActor
  private func scrollDownToTheOldestToReviewAndOpenAndChangeIt(
    in app: XCUIApplication, screenshots names: (scrolled: String, changed: String),
    file: StaticString = #filePath, line: UInt = #line
  ) throws {
    let list = app.collectionViews.firstMatch
    let oldest = app.photoGroup(ofTheDay: Self.day(ofThePhotoGroupOf: Self.oldestToReview))
    let newest = app.photoGroup(ofTheDay: Self.day(ofThePhotoGroupOf: Self.newestToReview))
    XCTAssertTrue(newest.waitForExistence(timeout: 10), file: file, line: line)
    XCTAssertFalse(
      list.showsWhole(oldest), "the screen shows every Photo Group to review", file: file,
      line: line)

    list.scrollDown(to: oldest, file: file, line: line)

    XCTAssertFalse(list.showsWhole(newest), "the list did not scroll", file: file, line: line)
    app.assertTheSubtitle("8 groups to review", file: file, line: line)
    screenshot(names.scrolled)
    oldest.tap()
    app.assertThePhotoGroupScreenShows(photos: 2, file: file, line: line)
    let notKept = try XCTUnwrap(
      app.gridPhotos.allElementsBoundByIndex.first { $0.keepMarks.count == 0 }, file: file,
      line: line)
    notKept.keepToggle.tap()
    assertKeepers([0, 1], of: 2, in: app, file: file, line: line)
    screenshot(names.changed)
  }

  /// On the Reviewed tab, scrolls its list down to the oldest reviewed Photo
  /// Group, past the screen's edge, as the User does, where the newest
  /// leaves the screen.
  @MainActor
  private func scrollDownToTheOldestReviewed(
    in app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line
  ) {
    let list = app.collectionViews.firstMatch
    let oldest = app.photoGroup(ofTheDay: Self.day(ofThePhotoGroupOf: Self.oldestReviewed))
    let newest = app.photoGroup(ofTheDay: Self.day(ofThePhotoGroupOf: Self.newestReviewed))
    XCTAssertTrue(newest.waitForExistence(timeout: 10), file: file, line: line)
    XCTAssertFalse(
      list.showsWhole(oldest), "the screen shows every reviewed Photo Group", file: file,
      line: line)

    list.scrollDown(to: oldest, file: file, line: line)

    XCTAssertFalse(list.showsWhole(newest), "the list did not scroll", file: file, line: line)
    app.assertTheSubtitle("8 groups", file: file, line: line)
  }

  /// The day the Photo Group of the many-photo-groups Fixture's Photo of the
  /// number given, from 1 to 16, shows: that of its copy, its newest Photo,
  /// saved as many weeks after the Photo, which was taken an hour after the
  /// one before it, the first on 1 June 2026 at 10:00 UTC.
  private static func day(ofThePhotoGroupOf number: Int) -> Date {
    let photo = 1_780_308_000 + TimeInterval(number - 1) * 3_600
    return Date(timeIntervalSince1970: photo + TimeInterval(number) * 7 * 86_400)
  }
}
