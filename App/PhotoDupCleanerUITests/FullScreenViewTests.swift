import XCTest

// The full-screen view (spec 0002, user stories 33 to 36), mostly on the one
// Photo Group of the copies-far-apart Fixture, whose Photos it shows newest
// first: the copies of its second Photo saved again a year and three months
// later, each smaller, and the second Photo, the largest, which is its
// Suggestion's Keeper. The Stand-ins take five seconds for each Original
// (`Fixture.originalPace`), so the view shows its progress first.
final class FullScreenViewTests: XCTestCase {
  override func setUp() {
    continueAfterFailure = false
  }

  /// The older of the two Photo Groups of the series Fixture is its four
  /// shots, each 4032 × 3024, whose thumbnails are 512 × 384, taken half a
  /// minute apart from 1 June 2026, 12:10 UTC.
  @MainActor
  func testATapOnAPhotoShowsItsOriginalFullScreenAndClosingReturnsToThePhotoGroupScreen() throws {
    let app = XCUIApplication.onStandIns(fixture: "series")
    app.launch()
    app.scanUntilItIsComplete(photos: 12)
    let shots = app.photoGroups.element(boundBy: 1)
    XCTAssertTrue(shots.waitForExistence(timeout: 10))
    shots.tap()
    let photoGroupScreen = app.navigationBars["4 photos"]
    app.assertThePhotoGroupScreenShows(photos: 4)
    XCTAssertTrue(
      app.staticTexts[
        "Tap a photo to see it full-screen. Tap its checkmark to keep it, or to stop keeping it."
      ].exists, "the screen does not say how to see a photo full-screen")

    app.openFullScreen(photo: 1)

    // At once, since the Original comes five seconds after the tap, and
    // `waitForExistence` first looks a second after it starts.
    let loading = app.activityIndicators.firstMatch
    XCTAssertTrue(
      loading.exists || loading.waitForExistence(timeout: 3), "no progress while the Original loads"
    )
    XCTAssertTrue(app.staticTexts["Loading the photo…"].exists)
    XCTAssertFalse(
      photoGroupScreen.isHittable, "the full-screen view does not cover the Photo Group screen")
    screenshot("50-a-tap-shows-the-photo-full-screen-while-its-original-loads")

    // The third shot, taken a minute after the first.
    app.assertFullScreenShows(
      photo: 1, of: 4, taken: Date(timeIntervalSince1970: 1_780_315_860),
      resolution: "4032 × 3024")
    let original = try XCTUnwrap(app.shownOriginal)
    XCTAssertFalse(loading.exists)
    // Fitted to the screen's width, since it is wider than tall.
    XCTAssertEqual(original.frame.width, app.frame.width, accuracy: 1)
    screenshot("51-the-full-screen-view-shows-the-original-at-full-quality")

    app.closeTheFullScreenView(photos: 4)

    XCTAssertFalse(original.exists)
    screenshot("52-closing-the-full-screen-view-returns-to-the-photo-group-screen")
  }

  /// A swipe to the left shows the next Photo, the older, and one to the
  /// right the previous, the newer, each with its Original; at the last
  /// Photo, a swipe to the left shows no other, and at the first, one to the
  /// right shows no other.
  @MainActor
  func testASwipeShowsTheNextOrThePreviousPhotoOfThePhotoGroupAndEndsAtItsFirstAndItsLast() {
    let app = XCUIApplication.launchedOnThePhotoGroupOfTheCopies()
    app.openFullScreen(photo: 1)
    assertFullScreenShowsTheCopies(photo: 1, in: app)

    app.swipeLeft()

    assertFullScreenShowsTheCopies(photo: 2, in: app)
    screenshot("63-a-swipe-shows-the-next-photo-of-the-photo-group")

    app.swipeLeft()

    assertFullScreenShowsTheCopies(photo: 2, in: app)
    screenshot("64-at-the-last-photo-of-the-photo-group-a-swipe-shows-no-other")

    app.swipeRight()
    assertFullScreenShowsTheCopies(photo: 1, in: app)
    app.swipeRight()
    assertFullScreenShowsTheCopies(photo: 0, in: app)

    app.swipeRight()

    assertFullScreenShowsTheCopies(photo: 0, in: app)
    screenshot("65-at-the-first-photo-of-the-photo-group-a-swipe-back-shows-no-other")
  }

  /// Where each Original comes at once (`--original-pace 0`), as on the
  /// iPhone, where it comes in a fraction of a second, so while the swipe to
  /// its Photo still moves, each swipe still ends on one Photo, whole and in
  /// the middle of the screen, and not between two, each in part: the first
  /// after the view opens too, whose Photo's page the view has not made yet.
  /// A tap on the dots to the right of the dot of the Photo shown shows the
  /// next, whole too. On the four shots of the series Fixture, taken half a
  /// minute apart from 1 June 2026, 12:10 UTC, newest first.
  @MainActor
  func testASwipeEndsOnOnePhotoWholeWhereItsOriginalComesWhileTheSwipeMoves() {
    let app = XCUIApplication.onStandIns(fixture: "series")
    app.setLaunchArgument("--original-pace", to: "0")
    app.launch()
    app.scanUntilItIsComplete(photos: 12)
    app.openPhotoGroup(1, photos: 4)
    app.openFullScreen(photo: 0)
    app.assertOneOriginalShowsWhole()

    app.swipeLeft()

    app.assertOneOriginalShowsWhole()
    app.assertFullScreenShows(
      photo: 1, of: 4, taken: Date(timeIntervalSince1970: 1_780_315_860),
      resolution: "4032 × 3024")
    screenshot("973-a-swipe-ends-on-one-photo-whose-original-came-while-it-moved")

    app.swipeLeft()
    app.assertOneOriginalShowsWhole()
    app.swipeLeft()
    app.assertOneOriginalShowsWhole()
    app.swipeRight()

    app.assertOneOriginalShowsWhole()
    app.assertFullScreenShows(
      photo: 2, of: 4, taken: Date(timeIntervalSince1970: 1_780_315_830),
      resolution: "4032 × 3024")
    screenshot("974-a-swipe-back-ends-on-one-photo-whole-too")

    app.pageIndicator.coordinate(withNormalizedOffset: CGVector(dx: 0.9, dy: 0.5)).tap()

    app.assertOneOriginalShowsWhole()
    app.assertFullScreenShows(
      photo: 3, of: 4, taken: Date(timeIntervalSince1970: 1_780_315_800),
      resolution: "4032 × 3024")
  }

  /// The copies-far-apart-offline Fixture's Photo Group holds the Photos of
  /// the copies-far-apart Fixture's, of which the newest, the copy saved a
  /// year later, has an Original that never comes, as one only in iCloud
  /// Photos while the iPhone is offline: the full-screen view shows its
  /// progress, and then says that the photo did not load, with its title and
  /// Keep button as for any other. A swipe shows the next Photo with its
  /// Original all the same.
  @MainActor
  func testAPhotoWhoseOriginalDoesNotComeShowsItsProgressAndThenSaysItDidNotLoad() {
    let app = XCUIApplication.launchedOnThePhotoGroupOfTheCopies(
      fixture: "copies-far-apart-offline")
    app.openFullScreen(photo: 0)

    // At once, since the Stand-ins take five seconds before the Original
    // fails, as long as they take before one comes.
    let loading = app.activityIndicators.firstMatch
    XCTAssertTrue(
      loading.exists || loading.waitForExistence(timeout: 3), "no progress while the Original loads"
    )
    let notLoaded = app.staticTexts["Photo Not Loaded"]
    XCTAssertTrue(
      notLoaded.waitForExistence(timeout: 30), "the view does not say that the photo did not load")
    XCTAssertTrue(app.staticTexts["This photo did not load."].exists)
    XCTAssertTrue(loading.waitForNonExistence(timeout: 10), "the progress does not end")
    assertFullScreenShowsTheCopies(photo: 0, withItsOriginal: false, in: app)
    XCTAssertNil(app.shownOriginal, "an Original shows")
    XCTAssertTrue(app.belowThePhoto.keepToggle.exists, "no Keep button")
    screenshot("49-full-screen-says-that-a-photo-whose-original-does-not-come-did-not-load")

    app.swipeLeft()

    assertFullScreenShowsTheCopies(photo: 1, in: app)
    // The first Photo's page stays beside the screen, where XCTest cannot
    // tell whether its text is hittable.
    XCTAssertFalse(
      notLoaded.exists && app.frame.intersects(notLoaded.frame),
      "the next Photo says that it did not load")
  }

  /// The Keep button of the full-screen view marks the newest copy, which is
  /// no Keeper, and after a swipe to the oldest Photo, the Suggestion's
  /// Keeper, unmarks that, which the newest copy now keeps company: the
  /// Photo Group screen shows the same once the view closes.
  @MainActor
  func testKeepToggledInFullScreenShowsOnThePhotoGroupScreenAfterwards() {
    let app = XCUIApplication.launchedOnThePhotoGroupOfTheCopies()
    app.openFullScreen(photo: 0)
    assertFullScreenShowsTheCopies(photo: 0, in: app)
    XCTAssertFalse(app.belowThePhoto.keepToggle.isSelected)

    app.belowThePhoto.keepToggle.tap()

    assertTheKeepButton(isSelected: true, in: app)
    screenshot("66-keep-toggled-in-full-screen")

    app.swipeLeft()
    app.swipeLeft()
    assertFullScreenShowsTheCopies(photo: 2, in: app)
    assertTheKeepButton(isSelected: true, in: app)
    app.belowThePhoto.keepToggle.tap()
    assertTheKeepButton(isSelected: false, in: app)
    XCTAssertFalse(app.alerts.firstMatch.exists, "an alert says why the Keeper stayed")
    app.closeTheFullScreenView(photos: 3)

    assertKeepers([0], of: 3, in: app)
    screenshot("67-the-photo-group-screen-shows-keep-as-toggled-in-full-screen")
  }

  /// The second Photo, the oldest, is its Photo Group's only Keeper.
  @MainActor
  func testInFullScreenTheLastKeeperStaysAndTheScreenSaysWhy() {
    let app = XCUIApplication.launchedOnThePhotoGroupOfTheCopies()
    app.openFullScreen(photo: 2)
    assertFullScreenShowsTheCopies(photo: 2, in: app)

    app.belowThePhoto.keepToggle.tap()

    assertTheLastKeeperStays(
      screenshot: "69-in-full-screen-the-last-keeper-stays-and-the-screen-says-why", in: app)
    assertTheKeepButton(isSelected: true, in: app)
    app.closeTheFullScreenView(photos: 3)
    assertKeepers([2], of: 3, in: app)
  }

  /// The second of the three Photo Groups of the favorites-and-edited
  /// Fixture, newest first: two copies of its first Photo, both marked
  /// favorites, which are its two Keepers, the second saved again a day after
  /// the first Photo, at 4032 × 3024, and the first Photo.
  @MainActor
  func testInFullScreenAFavoriteStaysAndTheScreenSaysWhy() {
    let app = XCUIApplication.launchedOnThePhotoGroupOfTheFavorites()
    app.openFullScreen(photo: 1)
    app.assertFullScreenShows(
      photo: 1, of: 3, taken: Date(timeIntervalSince1970: 1_780_394_400),
      resolution: "4032 × 3024")
    XCTAssertTrue(app.belowThePhoto.images["Favorite"].exists, "no heart of a favorite")

    app.belowThePhoto.keepToggle.tap()

    assertTheFavoriteStays(
      screenshot: "68-in-full-screen-a-favorite-stays-kept-and-the-screen-says-why", in: app)
    assertTheKeepButton(isSelected: true, in: app)
    app.closeTheFullScreenView(photos: 3)
    assertKeepers([0, 1], of: 3, in: app)
  }

  /// A tap near the edge of a Photo's square shows that Photo full-screen, as
  /// a tap at its middle does, and no other Photo, and VoiceOver outlines
  /// each Photo within its own square. The Photos are 4 : 3, so each
  /// thumbnail, scaled to fill its square and cut off at its edges, is wider
  /// than the square: a tap lands inside the edges the first two Photos face
  /// each other with, where the cut-off part of the other's thumbnail lies
  /// (`PhotoThumbnail`).
  @MainActor
  func testATapNearTheEdgeOfAPhotoShowsThatPhotoFullScreen() {
    let app = XCUIApplication.launchedOnThePhotoGroupOfTheCopies()

    tap(photo: 0, insideItsEdge: .right, in: app)
    assertFullScreenShowsTheCopies(photo: 0, in: app)
    app.closeTheFullScreenView(photos: 3)
    tap(photo: 1, insideItsEdge: .left, in: app)

    assertFullScreenShowsTheCopies(photo: 1, in: app)
    screenshot("89-a-tap-near-the-edge-of-a-photo-shows-that-photo-and-not-the-one-beside-it")
    app.closeTheFullScreenView(photos: 3)
    assertKeepers([2], of: 3, in: app)
    XCTAssertFalse(
      app.gridPhotos.element(boundBy: 0).frame.intersects(
        app.gridPhotos.element(boundBy: 1).frame),
      "the frames of the first two Photos, as VoiceOver outlines them, overlap")
  }

  /// When the Photos of the copies-far-apart Fixture's Photo Group were
  /// taken, newest first, and their resolutions: the copy saved a year after
  /// the second Photo, the copy saved three months after it, and the second
  /// Photo, taken on 1 June 2026 at 11:00 UTC.
  private static let copies = [
    (taken: Date(timeIntervalSince1970: 1_811_847_600), resolution: "400 × 300"),
    (taken: Date(timeIntervalSince1970: 1_788_087_600), resolution: "1600 × 1200"),
    (taken: Date(timeIntervalSince1970: 1_780_311_600), resolution: "4032 × 3024"),
  ]

  /// Asserts that the full-screen view shows the Photo of the copies-far-apart
  /// Fixture's Photo Group at the position given, newest first from 0, and,
  /// `withItsOriginal`, its Original.
  @MainActor
  private func assertFullScreenShowsTheCopies(
    photo index: Int, withItsOriginal: Bool = true, in app: XCUIApplication,
    file: StaticString = #filePath, line: UInt = #line
  ) {
    let photo = Self.copies[index]
    app.assertFullScreenShows(
      photo: index, of: Self.copies.count, taken: photo.taken, resolution: photo.resolution,
      withItsOriginal: withItsOriginal, file: file, line: line)
  }

  /// Asserts that the full-screen view's Keep button (`keepToggle`) reads
  /// "Keep", and is
  /// selected, as for a Photo that stays, where `isSelected`, once a tap on
  /// it has toggled it in a task of its own.
  @MainActor
  private func assertTheKeepButton(
    isSelected: Bool, in app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line
  ) {
    let keep = app.belowThePhoto.keepToggle
    let toggled = XCTNSPredicateExpectation(
      predicate: NSPredicate(format: "selected == %@", NSNumber(value: isSelected)), object: keep)
    _ = XCTWaiter.wait(for: [toggled], timeout: 10)
    XCTAssertEqual(keep.label, "Keep", file: file, line: line)
    XCTAssertEqual(keep.isSelected, isSelected, "Keep is selected", file: file, line: line)
  }

  /// Taps the Photo of the Photo Group screen's grid at the position given,
  /// newest first from 0, at the middle of the edge given of its square, 6
  /// points inside it. The square is centered on the thumbnail's frame, and
  /// its side is the frame's shorter side, whether the frame is the square
  /// or the thumbnail scaled to fill it.
  @MainActor
  private func tap(photo index: Int, insideItsEdge edge: Edge, in app: XCUIApplication) {
    let thumbnail = app.gridPhotos.element(boundBy: index).thumbnails.firstMatch.frame
    let halfSide = min(thumbnail.width, thumbnail.height) / 2
    let x =
      switch edge {
      case .left: thumbnail.midX - halfSide + 6
      case .right: thumbnail.midX + halfSide - 6
      }
    app.point(x: x, y: thumbnail.midY).tap()
  }

  /// The left or right edge of a Photo's square in the Photo Group screen's
  /// grid.
  private enum Edge {
    case left, right
  }
}
