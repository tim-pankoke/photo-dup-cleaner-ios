import XCTest

/// The tabs while the app checks the library, at launch and on a return to
/// the app, and while a Scan runs (spec 0004): the store reads and saves away
/// from the main thread, so the lists scroll, a Photo Group opens and
/// changes, and the tabs switch, while the screens say what they said
/// before; and a swipe on a row of the Similar Photos tab reviews its Photo
/// Group then too (spec 0005, The swipe). On the many-photo-groups Fixture:
/// sixteen Photo Groups of a Photo and its copy, each of another day, of
/// which the User reviewed the eight oldest, so each tab lists eight, more
/// than the screen holds, and a new Photo in none.
final class ListsWhileTheAppWorksTests: XCTestCase {
  /// How many seconds the Stand-ins take to hand out their Photos where a
  /// test works on the lists while the app checks the library: long enough
  /// to scroll, open a Photo Group and change it, on a slow runner too. 30
  /// seconds ran out before two of the tests were done, on a machine that
  /// ran two full `make e2e` at once, each on four simulators. A test that
  /// waits for the check to end waits only until it ends.
  ///
  /// The time is a window, and not a hold that a test lets go, as
  /// `--hold-after` holds a Scan, since the Stand-ins have no such hold on
  /// the reading: `--hold-after` holds a Check only once it comes to a Photo
  /// new to the library, after the reading these tests watch, and lets it go
  /// only as the app leaves the foreground, where these tests need the check
  /// to end in front of the User; and the Scan of
  /// `testBeforeAScanHasReadTheLibraryTheListScrollsBackUpToItsSpinner()`
  /// takes the same time to read. Each test asserts that the app still
  /// works where a screenshot shows it working, so a window too short fails
  /// it, and never passes a screenshot of the app done.
  private static let readingPace = 60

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

  /// The User scrolls the list down, opens and changes a Photo Group, and
  /// scrolls back up to "Checking for changes…", which still shows, with
  /// its spinner.
  @MainActor
  func testWhileTheAppChecksForChangesTheSimilarPhotosListScrollsAndAPhotoGroupOpensAndChanges()
    throws
  {
    let app = launchedAgainWhileItChecksForChanges()

    try scrollDownToTheOldestToReviewAndOpenAndChangeIt(
      in: app,
      screenshots: (
        "830-while-the-app-checks-for-changes-the-similar-photos-list-scrolls",
        "831-while-the-app-checks-for-changes-a-photo-group-opens-and-changes"
      ))

    app.backToSimilarPhotos.tap()
    scrollBackUpToTheCheck(
      in: app,
      screenshots: (
        "838-while-the-app-checks-for-changes-the-list-scrolls-back-up-to-the-check",
        "841-scrolled-back-up-to-the-check-it-shows-its-spinner"
      ))
    XCTAssertTrue(
      app.checkingForChanges.waitForNonExistence(timeout: TimeInterval(Self.readingPace * 3)))
    app.assertTheSubtitle("8 groups to review")
    XCTAssertTrue(app.findSimilarPhotos.exists)
  }

  /// At launch, the User looks through the Reviewed tab while the app
  /// checks; once it is done, they leave the app and return to it, and look
  /// through the Similar Photos tab while it checks again, of which
  /// "Checking for changes…" shows its spinner before and after the list
  /// scrolls it away.
  @MainActor
  func testWhileTheAppChecksForChangesAtLaunchAndOnAReturnTheTabsSwitchAndTheListsScroll() throws {
    let app = launchedAgainWhileItChecksForChanges()

    app.goToTheReviewedTab()

    app.assertTheSubtitle("8 groups")
    XCTAssertTrue(app.deletingWaitsForTheCheck.waitForExistence(timeout: 10))
    scrollDown(
      toThePhotoGroupOf: Self.oldestReviewed, fromThatOf: Self.newestReviewed, saying: "8 groups",
      in: app)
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
    app.assertCheckingForChangesShowsItsSpinner()
    try scrollDownToTheOldestToReviewAndOpenAndChangeIt(
      in: app,
      screenshots: (
        "836-on-a-return-while-the-app-checks-for-changes-the-similar-photos-list-scrolls",
        "837-on-a-return-while-the-app-checks-for-changes-a-photo-group-opens-and-changes"
      ))
    app.backToSimilarPhotos.tap()
    scrollBackUpToTheCheck(
      in: app,
      screenshots: (
        "840-on-a-return-while-the-app-checks-for-changes-the-list-scrolls-back-up-to-the-check",
        "842-on-a-return-scrolled-back-up-to-the-check-it-shows-its-spinner"
      ))
  }

  @MainActor
  func testWhileAScanRunsTheListsScrollAPhotoGroupOpensAndChangesAndTheTabsSwitch() throws {
    let app = launchedAgainWhileAScanRuns()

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
    scrollDown(
      toThePhotoGroupOf: Self.oldestReviewed, fromThatOf: Self.newestReviewed, saying: "8 groups",
      in: app)
    screenshot("835-while-a-scan-runs-the-tabs-switch-and-the-reviewed-list-scrolls")
    app.goToTheSimilarPhotosTab()
    scrollBackUp(
      to: app.lookingThroughThePhotos, in: app,
      screenshot: "839-while-a-scan-runs-the-list-scrolls-back-up-to-its-progress")
    XCTAssertTrue(
      app.collectionViews.firstMatch.showsWhole(app.photosChecked("32", of: 33)),
      "the Scan is no longer held")
  }

  /// Once the app has checked the library, the User starts a Scan, and
  /// scrolls the list down and back up to it before it has read the library,
  /// which the Stand-ins hold up `readingPace` seconds, as a large library
  /// does: below its headline, its spinner still spins, as before the
  /// scroll.
  @MainActor
  func testBeforeAScanHasReadTheLibraryTheListScrollsBackUpToItsSpinner() {
    let app = launchedAgainWhileItChecksForChanges()
    XCTAssertTrue(
      app.checkingForChanges.waitForNonExistence(timeout: TimeInterval(Self.readingPace * 3)))

    app.startAScan()

    XCTAssertTrue(app.lookingThroughThePhotos.waitForExistence(timeout: 10))
    app.assertTheScanShowsItsSpinner()
    scrollDown(
      toThePhotoGroupOf: Self.oldestToReview, fromThatOf: Self.newestToReview,
      saying: "8 groups to review", in: app)
    scrollBackUp(
      to: app.lookingThroughThePhotos, in: app,
      screenshot: "843-before-a-scan-has-read-the-library-the-list-scrolls-back-up-to-it")
    app.assertTheScanShowsItsSpinner()
    screenshot(
      "844-scrolled-back-up-to-a-scan-before-it-has-read-the-library-it-shows-its-spinner",
      of: app.lookingThroughThePhotosRow)
    XCTAssertFalse(
      app.photosChecked("[0-9]+", of: 33).exists,
      "the Scan had read the library before the screenshot")
  }

  /// While the app checks for changes, a full swipe to the left on the
  /// newest Photo Group to review is Done, and one to the right on the next
  /// is Keep All, as on their screens then (spec 0005, The swipe): both leave
  /// the list for the Reviewed tab, and the numbers under the tabs' titles
  /// change, while the screens say that the app checks.
  @MainActor
  func testWhileTheAppChecksForChangesASwipeReviewsAPhotoGroup() {
    let app = launchedAgainWhileItChecksForChanges()

    swipeTheNewestToReviewToDoneAndTheNextToKeepAll(
      in: app, whileShowing: (app.checkingForChanges, app.deletingWaitsForTheCheck),
      screenshots: (
        "967-while-the-app-checks-for-changes-a-swipe-to-the-left-is-done",
        "968-while-the-app-checks-for-changes-the-photo-groups-swiped-show-on-reviewed"
      ))
  }

  /// While a Scan runs, held before the new Photo, the swipes review as
  /// while the app checks for changes
  /// (`testWhileTheAppChecksForChangesASwipeReviewsAPhotoGroup()`).
  @MainActor
  func testWhileAScanRunsASwipeReviewsAPhotoGroup() {
    let app = launchedAgainWhileAScanRuns()

    swipeTheNewestToReviewToDoneAndTheNextToKeepAll(
      in: app, whileShowing: (app.lookingThroughThePhotos, app.deletingWaitsForTheScan),
      screenshots: (
        "969-while-a-scan-runs-a-swipe-to-the-left-is-done",
        "970-while-a-scan-runs-the-photo-groups-swiped-show-on-reviewed"
      ))
  }

  /// On the Similar Photos tab, swipes all the way to the left on the newest
  /// Photo Group to review, which is Done, asserts that the status given
  /// still shows at the top of its list, and keeps the first screenshot
  /// named; then all the way to the right on the next, which is Keep All. On
  /// the Reviewed tab, which then says it lists ten Photo Groups, asserts
  /// that those two show first
  /// (`assertTheReviewedTabShowsTheSwipedPhotoGroups(in:)`) and that the
  /// line given still shows under its Delete button, and keeps the second. So
  /// both screenshots show the swipes while the app works.
  @MainActor
  private func swipeTheNewestToReviewToDoneAndTheNextToKeepAll(
    in app: XCUIApplication,
    whileShowing working: (similarPhotos: XCUIElement, reviewed: XCUIElement),
    screenshots names: (done: String, reviewed: String),
    file: StaticString = #filePath, line: UInt = #line
  ) {
    swipeAllTheWay(
      .left, onThePhotoGroupOf: Self.newestToReview, leaving: "7 groups to review", in: app,
      file: file, line: line)
    XCTAssertTrue(
      working.similarPhotos.exists, "the app was done before the screenshot", file: file,
      line: line)
    screenshot(names.done)
    swipeAllTheWay(
      .right, onThePhotoGroupOf: Self.newestToReview - 1, leaving: "6 groups to review", in: app,
      file: file, line: line)
    app.goToTheReviewedTab(file: file, line: line)
    app.assertTheSubtitle("10 groups", file: file, line: line)
    assertTheReviewedTabShowsTheSwipedPhotoGroups(in: app, file: file, line: line)
    XCTAssertTrue(
      working.reviewed.exists, "the app was done before the screenshot", file: file, line: line)
    screenshot(names.reviewed)
  }

  /// Swipes all the way across, in the direction given, the Photo Group to
  /// review of the Photo of the number given, on the Similar Photos tab, and
  /// waits until it leaves the list, and the tab says the subtitle given
  /// under its title.
  @MainActor
  private func swipeAllTheWay(
    _ direction: SwipeDirection, onThePhotoGroupOf number: Int, leaving subtitle: String,
    in app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line
  ) {
    let photoGroup = app.photoGroup(ofTheDay: Self.day(ofThePhotoGroupOf: number))
    XCTAssertTrue(photoGroup.waitForExistence(timeout: 10), file: file, line: line)
    photoGroup.swipeAllTheWay(direction)
    XCTAssertTrue(
      photoGroup.waitForNonExistence(timeout: 10), "the Photo Group is still to review",
      file: file, line: line)
    app.assertTheSubtitle(subtitle, file: file, line: line)
  }

  /// Asserts that the Reviewed tab lists first the two Photo Groups to
  /// review the newest, which the tests swiped: that of the sixteenth Photo,
  /// done with the one Photo its Suggestion keeps, and that of the
  /// fifteenth, which keeps both.
  @MainActor
  private func assertTheReviewedTabShowsTheSwipedPhotoGroups(
    in app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line
  ) {
    let done = app.photoGroups.element(boundBy: 0)
    let keptAll = app.photoGroups.element(boundBy: 1)
    for (photoGroup, number, keepers) in [
      (done, Self.newestToReview, 1), (keptAll, Self.newestToReview - 1, 2),
    ] {
      XCTAssertTrue(photoGroup.waitForExistence(timeout: 10), file: file, line: line)
      XCTAssertEqual(
        photoGroup.staticTexts["Date"].label,
        Self.day(ofThePhotoGroupOf: number).formatted(date: .abbreviated, time: .omitted),
        file: file, line: line)
      XCTAssertEqual(photoGroup.keepMarks.count, keepers, file: file, line: line)
    }
  }

  /// The app launched again on the many-photo-groups Fixture while a Scan
  /// runs, held before the new Photo, on the Similar Photos tab, which says
  /// that eight Photo Groups are to review. The User cancelled the first
  /// Scan once it was done with every Photo but the new one, so that the
  /// Photo Groups of the others show, partial, while the next Scan runs:
  /// after a complete one, the launch's Check would analyze the new Photo,
  /// and a Scan started meanwhile would end the hold as it takes the Check's
  /// place.
  @MainActor
  private func launchedAgainWhileAScanRuns(
    file: StaticString = #filePath, line: UInt = #line
  ) -> XCUIApplication {
    let app = XCUIApplication.onStandIns(fixture: "many-photo-groups", holdingTheScanAfter: 32)
    app.launch()
    app.startAScanAndCancelIt(heldAfter: 32, of: 33, file: file, line: line)
    app.terminate()
    app.launchAgainOnItsStore()
    XCTAssertTrue(
      app.checkingForChanges.waitForNonExistence(timeout: 30), file: file, line: line)
    app.startAHeldScan(heldAfter: 32, of: 33, file: file, line: line)
    XCTAssertTrue(app.lookingThroughThePhotos.exists, file: file, line: line)
    app.assertTheSubtitle("8 groups to review", file: file, line: line)
    return app
  }

  /// The app launched on the many-photo-groups Fixture after a complete Scan of
  /// it, again on its store, while it checks the library, which the
  /// Stand-ins hold up `readingPace` seconds, on the Similar Photos tab,
  /// which says "Checking for changes…", with its spinner, and that eight
  /// Photo Groups are to review.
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
    app.assertCheckingForChangesShowsItsSpinner(file: file, line: line)
    app.assertTheSubtitle("8 groups to review", file: file, line: line)
    return app
  }

  /// On the Similar Photos tab, scrolls its list down to the oldest Photo
  /// Group to review (`scrollDown(toThePhotoGroupOf:fromThatOf:saying:in:)`),
  /// keeping the first screenshot named; opens it, and marks the Photo its
  /// Suggestion does not keep as a Keeper too, keeping the second.
  @MainActor
  private func scrollDownToTheOldestToReviewAndOpenAndChangeIt(
    in app: XCUIApplication, screenshots names: (scrolled: String, changed: String),
    file: StaticString = #filePath, line: UInt = #line
  ) throws {
    let oldest = scrollDown(
      toThePhotoGroupOf: Self.oldestToReview, fromThatOf: Self.newestToReview,
      saying: "8 groups to review", in: app, file: file, line: line)
    screenshot(names.scrolled)
    oldest.tap()
    app.assertThePhotoGroupScreenShows(photos: 2, file: file, line: line)
    try app.keepTheNewestPhotoNotKept(file: file, line: line)
    assertKeepers([0, 1], of: 2, in: app, file: file, line: line)
    screenshot(names.changed)
  }

  /// Scrolls the Similar Photos tab's list back up to the status given at
  /// its top, "Checking for changes…" or the Scan's progress, asserts that
  /// the tab still says that eight Photo Groups are to review, and keeps the
  /// screenshot named of the status and the number together; then asserts
  /// that the status still shows, so that the screenshot shows the list
  /// while the app works.
  @MainActor
  private func scrollBackUp(
    to status: XCUIElement, in app: XCUIApplication, screenshot name: String,
    file: StaticString = #filePath, line: UInt = #line
  ) {
    app.collectionViews.firstMatch.scrollUp(to: status, file: file, line: line)
    app.assertTheSubtitle("8 groups to review", file: file, line: line)
    screenshot(name)
    XCTAssertTrue(status.exists, "the app was done before the screenshot", file: file, line: line)
  }

  /// Scrolls the Similar Photos tab's list back up to "Checking for
  /// changes…" (`scrollBackUp(to:in:screenshot:)`), keeping the first
  /// screenshot named, of the list; asserts that it shows its spinner beside
  /// it, as before the list scrolled it away, and keeps the second, of its
  /// row.
  @MainActor
  private func scrollBackUpToTheCheck(
    in app: XCUIApplication, screenshots names: (list: String, row: String),
    file: StaticString = #filePath, line: UInt = #line
  ) {
    scrollBackUp(
      to: app.checkingForChanges, in: app, screenshot: names.list, file: file, line: line)
    app.assertCheckingForChangesShowsItsSpinner(file: file, line: line)
    screenshot(names.row, of: app.checkingForChangesRow)
  }

  /// Scrolls the list of the tab selected down past the screen's edge, as
  /// the User does, from its first Photo Group, that of the Photo `newest`,
  /// to its last, that of the Photo `oldest`, until the first leaves the
  /// screen; asserts that the tab still says the subtitle given under its
  /// title, and returns the last Photo Group.
  @MainActor @discardableResult
  private func scrollDown(
    toThePhotoGroupOf oldest: Int, fromThatOf newest: Int, saying subtitle: String,
    in app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line
  ) -> XCUIElement {
    let list = app.collectionViews.firstMatch
    let last = app.photoGroup(ofTheDay: Self.day(ofThePhotoGroupOf: oldest))
    let first = app.photoGroup(ofTheDay: Self.day(ofThePhotoGroupOf: newest))
    XCTAssertTrue(first.waitForExistence(timeout: 10), file: file, line: line)
    XCTAssertFalse(
      list.showsWhole(last), "the screen shows every Photo Group of the tab", file: file,
      line: line)

    list.scrollDown(to: last, file: file, line: line)

    XCTAssertFalse(list.showsWhole(first), "the list did not scroll", file: file, line: line)
    app.assertTheSubtitle(subtitle, file: file, line: line)
    return last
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
