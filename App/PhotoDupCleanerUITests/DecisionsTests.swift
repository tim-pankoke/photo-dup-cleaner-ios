import XCTest

// The User's Decisions on the Photo Group screen (spec 0001, Decisions),
// mostly on the one Photo Group of the copies-far-apart Fixture, whose grid
// shows its Photos newest first: the copies of its second Photo saved again
// a year and three months later, each smaller, and the second Photo, the
// largest, which ranks first and is its Suggestion's Keeper.
final class DecisionsTests: XCTestCase {
  override func setUp() {
    continueAfterFailure = false
  }

  /// A tap on a Photo that is no Keeper marks it, and a tap on one of the
  /// Photo Group's two Keepers then, neither of them a favorite, unmarks it,
  /// while the other keeps its badge: the User stops keeping the first-ranked
  /// Photo, the Suggestion's own Keeper, and keeps the copy they marked.
  @MainActor
  func testATapMarksAPhotoAsAKeeperAndATapOnAKeeperUnmarksIt() {
    let app = launchAndOpenThePhotoGroupOfTheCopiesWithItsSecondPhotoMarked()
    screenshot("53-a-tap-marks-a-photo-as-a-keeper")
    XCTAssertFalse(
      app.gridPhotos.element(boundBy: Self.copied).staticTexts["Favorite"].exists,
      "the first-ranked Photo is a favorite")

    app.gridPhotos.element(boundBy: Self.copied).thumbnails.firstMatch.tap()

    assertKeepers([1], of: 3, in: app)
    XCTAssertFalse(app.alerts.firstMatch.exists, "an alert says why the Keeper stayed")
    screenshot("62-a-tap-on-a-keeper-unmarks-it-and-the-other-keeps-its-badge")
  }

  /// A tap near the edge of a Photo's square toggles that Photo's Keeper
  /// mark, as a tap at its middle does, and no other Photo's, and VoiceOver
  /// outlines each Photo within its own square. The Photos are 4 : 3, so
  /// each thumbnail, scaled to fill its square and cut off at its edges, is
  /// wider than the square: a tap lands inside the edges the first two Photos
  /// face each other with, where the cut-off part of the other's thumbnail
  /// lies (`PhotoThumbnail`). Neither of the two is a Keeper at first: the
  /// Suggestion keeps the third, the oldest.
  @MainActor
  func testATapNearTheEdgeOfAPhotoTogglesThatPhotoAlone() {
    let app = launchAndOpenThePhotoGroupOfTheCopies()

    tap(photo: 0, insideItsEdge: .right, in: app)
    assertKeepers([0, 2], of: 3, in: app)
    tap(photo: 1, insideItsEdge: .left, in: app)
    assertKeepers([0, 1, 2], of: 3, in: app)

    tap(photo: 0, insideItsEdge: .right, in: app)
    assertKeepers([1, 2], of: 3, in: app)
    XCTAssertFalse(app.alerts.firstMatch.exists, "an alert says why the Keeper stayed")
    screenshot("89-a-tap-near-the-edge-of-a-photo-unmarks-that-photo-and-not-the-one-beside-it")
    XCTAssertFalse(
      app.gridPhotos.element(boundBy: 0).frame.intersects(
        app.gridPhotos.element(boundBy: 1).frame),
      "the frames of the first two Photos, as VoiceOver outlines them, overlap")
  }

  @MainActor
  func testADecisionIsKeptAfterARelaunch() {
    let app = launchAndOpenThePhotoGroupOfTheCopiesWithItsSecondPhotoMarked()
    app.terminate()
    app.launchAgainOnItsStore()

    // The Photo Groups of the last Scan show at launch, without a Scan, with
    // the Decision: the list shows both Keepers first.
    let photoGroup = app.photoGroups.firstMatch
    XCTAssertTrue(photoGroup.waitForExistence(timeout: 10))
    assertThumbnails(3, in: photoGroup)
    XCTAssertEqual(photoGroup.keeperBadges.count, 2)
    XCTAssertFalse(app.lookingThroughThePhotos.exists)
    screenshot("54-after-a-relaunch-the-photo-groups-list-shows-the-keepers-of-the-decision")
    photoGroup.tap()
    openThePhotoGroupOfTheCopies(in: app, photos: 3, tapping: false)
    assertKeepers([1, 2], of: 3, in: app)
    screenshot("55-after-a-relaunch-the-photo-group-screen-shows-the-keepers-of-the-decision")
  }

  @MainActor
  func testTappingTheLastKeeperOfAPhotoGroupLeavesItMarkedAndTheScreenSaysWhy() {
    let app = launchAndOpenThePhotoGroupOfTheCopies()

    app.gridPhotos.element(boundBy: Self.copied).thumbnails.firstMatch.tap()

    assertTheAlert(
      "Keep at Least One Photo",
      says: "This is the only photo here marked Keep. Mark another one first.",
      screenshot: "56-the-last-keeper-of-a-photo-group-stays-and-the-screen-says-why", in: app)
    assertKeepers([Self.copied], of: 3, in: app)
  }

  /// The second of the three Photo Groups of the favorites-and-edited
  /// Fixture, newest first: two copies of its first Photo, both marked
  /// favorites, which are its two Keepers, and the first Photo.
  @MainActor
  func testTappingAFavoriteLeavesItAKeeperAndTheScreenSaysWhy() {
    let app = XCUIApplication.onStandIns(fixture: "favorites-and-edited")
    app.launch()
    app.scanUntilItIsComplete(photos: 13)
    XCTAssertTrue(app.photoGroups.element(boundBy: 1).waitForExistence(timeout: 10))
    app.photoGroups.element(boundBy: 1).tap()
    app.assertThePhotoGroupScreenShows(photos: 3)
    assertKeepers([0, 1], of: 3, in: app)

    app.gridPhotos.element(boundBy: 1).thumbnails.firstMatch.tap()

    assertTheAlert(
      "Favorites Are Always Kept",
      says:
        "This photo is a favorite. To stop keeping it, remove it from your favorites in Photos first.",
      screenshot: "57-a-favorite-stays-a-keeper-and-the-screen-says-why", in: app)
    assertKeepers([0, 1], of: 3, in: app)
  }

  /// The copies-far-apart-with-a-favorite Fixture is the library once the
  /// User marked the copied Photo a favorite in Photos, which leaves its
  /// Analysis as it is: the app launched on it, on its store, finds every
  /// Photo with its Analysis, and the copied Photo still ranks first, now
  /// as a favorite.
  @MainActor
  func testADecisionKeepsAPhotoMarkedAFavoriteSinceBesideItsOwnKeepers() {
    let app = launchAndOpenThePhotoGroupOfTheCopiesWithItsSecondPhotoMarked()
    // The Decision keeps the second-ranked Photo alone, and not the copied
    // one, which ranks first.
    app.gridPhotos.element(boundBy: Self.copied).thumbnails.firstMatch.tap()
    assertKeepers([1], of: 3, in: app)
    app.terminate()

    app.launchAgainOnItsStore(onFixture: "copies-far-apart-with-a-favorite")
    app.scanUntilItIsComplete(photos: 8)

    // The Decision applies, and keeps the favorite besides.
    let photoGroup = app.photoGroups.firstMatch
    XCTAssertTrue(photoGroup.waitForExistence(timeout: 10))
    assertThumbnails(3, in: photoGroup)
    XCTAssertFalse(photoGroup.changedSinceTheDecision.exists)
    XCTAssertEqual(photoGroup.keeperBadges.count, 2)
    photoGroup.tap()
    openThePhotoGroupOfTheCopies(in: app, photos: 3, tapping: false)
    XCTAssertTrue(app.gridPhotos.element(boundBy: Self.copied).staticTexts["Favorite"].exists)
    assertKeepers([1, 2], of: 3, in: app)
    screenshot("61-a-decision-keeps-a-photo-marked-a-favorite-since-beside-its-own-keepers")
  }

  /// The copies-far-apart-with-another-copy Fixture is the library once the
  /// User saved a third copy of the second Photo, two years after it, at
  /// 800 × 600: the app launched on it, on its store, finds the Photos of
  /// the copies-far-apart Fixture with their Analyses, and the Check at
  /// launch analyzes the third copy alone, which joins the Photo Group,
  /// without a Scan. The app launched on the copies-far-apart Fixture again
  /// is the library once the User deleted that copy again.
  @MainActor
  func testAPhotoGroupThatGainedACopyIsMarkedAsChangedAndItsDecisionReturnsOnceTheCopyIsGone() {
    let app = launchAndOpenThePhotoGroupOfTheCopiesWithItsSecondPhotoMarked()
    app.terminate()

    app.launchAgainOnItsStore(onFixture: "copies-far-apart-with-another-copy")
    app.assertNoScanRanSinceTheLaunch(of: 9)

    // Its Suggestion applies, which keeps the second Photo alone.
    let photoGroup = app.photoGroups.firstMatch
    XCTAssertTrue(photoGroup.waitForExistence(timeout: 10))
    assertThumbnails(4, in: photoGroup)
    XCTAssertTrue(photoGroup.changedSinceTheDecision.exists)
    XCTAssertEqual(photoGroup.keeperBadges.count, 1)
    screenshot("58-a-photo-group-that-gained-a-copy-is-marked-as-changed-since-the-users-choice")
    photoGroup.tap()
    // The third copy, saved two years later, is the newest.
    openThePhotoGroupOfTheCopies(in: app, photos: 4, tapping: false)
    XCTAssertTrue(app.changedSinceTheDecision.exists)
    assertKeepers([3], of: 4, in: app)
    screenshot("59-the-photo-group-screen-marks-the-change-and-shows-the-suggestion")
    app.terminate()

    app.launchAgainOnItsStore(onFixture: "copies-far-apart")
    app.assertNoScanRanSinceTheLaunch(of: 8)

    XCTAssertTrue(photoGroup.waitForExistence(timeout: 10))
    assertThumbnails(3, in: photoGroup)
    XCTAssertFalse(photoGroup.changedSinceTheDecision.exists)
    XCTAssertEqual(photoGroup.keeperBadges.count, 2)
    screenshot("60-the-decision-returns-once-the-copy-is-gone")
  }

  /// The place in the grid, newest first from 0, of the copies-far-apart
  /// Fixture's second Photo, the oldest of its Photo Group, which its
  /// copies copy and which ranks first.
  private static let copied = 2

  /// Launches the app on the copies-far-apart Fixture, scans it, opens its
  /// one Photo Group, and asserts that the Photo Group keeps its first-ranked
  /// Photo alone, the copied one, as its Suggestion does.
  @MainActor
  private func launchAndOpenThePhotoGroupOfTheCopies(
    file: StaticString = #filePath, line: UInt = #line
  ) -> XCUIApplication {
    let app = XCUIApplication.onStandIns(fixture: "copies-far-apart")
    app.launch()
    app.scanUntilItIsComplete(photos: 8, file: file, line: line)
    openThePhotoGroupOfTheCopies(in: app, photos: 3, file: file, line: line)
    assertKeepers([Self.copied], of: 3, in: app, file: file, line: line)
    return app
  }

  /// Launches the app on the copies-far-apart Fixture, scans it, opens its
  /// one Photo Group, taps its second-ranked Photo, the copy saved three
  /// months later, in the middle of the grid, which is no Keeper yet, and
  /// asserts that the tap marked it a Keeper beside the first-ranked Photo.
  @MainActor
  private func launchAndOpenThePhotoGroupOfTheCopiesWithItsSecondPhotoMarked(
    file: StaticString = #filePath, line: UInt = #line
  ) -> XCUIApplication {
    let app = launchAndOpenThePhotoGroupOfTheCopies(file: file, line: line)
    app.gridPhotos.element(boundBy: 1).thumbnails.firstMatch.tap()
    assertKeepers([1, Self.copied], of: 3, in: app, file: file, line: line)
    return app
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

  /// Opens the one Photo Group of the copies-far-apart Fixture from the list,
  /// where `tapping`, and waits until its screen shows its Photos, as many
  /// as given.
  @MainActor
  private func openThePhotoGroupOfTheCopies(
    in app: XCUIApplication, photos: Int, tapping: Bool = true, file: StaticString = #filePath,
    line: UInt = #line
  ) {
    if tapping {
      XCTAssertTrue(
        app.photoGroups.firstMatch.waitForExistence(timeout: 10), file: file, line: line)
      app.photoGroups.firstMatch.tap()
    }
    app.assertThePhotoGroupScreenShows(photos: photos, file: file, line: line)
  }

  /// Asserts that the app's alert titled as given shows, and says the
  /// message given, keeps a screenshot of it under the name given, and
  /// asserts that it is gone once the User taps OK.
  @MainActor
  private func assertTheAlert(
    _ title: String, says message: String, screenshot name: String, in app: XCUIApplication,
    file: StaticString = #filePath, line: UInt = #line
  ) {
    let alert = app.alerts[title]
    XCTAssertTrue(
      alert.waitForExistence(timeout: 10), "no alert “\(title)”", file: file, line: line)
    XCTAssertTrue(
      alert.staticTexts[message].exists, "the alert says otherwise", file: file, line: line)
    screenshot(name)
    alert.buttons["OK"].tap()
    XCTAssertTrue(alert.waitForNonExistence(timeout: 10), file: file, line: line)
  }

  /// Asserts that the Photo Group screen's grid shows `count` Photos, and the
  /// Keeper badge on those at the positions given, newest first from 0, and
  /// on no other. A tap toggles a Photo's Keeper mark in a task of its own,
  /// so it waits until each Photo shows as many badges as it should, by
  /// their count (`keeperBadges`).
  @MainActor
  private func assertKeepers(
    _ keepers: Set<Int>, of count: Int, in app: XCUIApplication, file: StaticString = #filePath,
    line: UInt = #line
  ) {
    XCTAssertTrue(
      app.gridPhotos.element(boundBy: count - 1).waitForExistence(timeout: 10), file: file,
      line: line)
    XCTAssertEqual(app.gridPhotos.count, count, file: file, line: line)
    for index in 0..<count {
      let badges = app.gridPhotos.element(boundBy: index).keeperBadges
      let expected = keepers.contains(index) ? 1 : 0
      let counted = XCTNSPredicateExpectation(
        predicate: NSPredicate(format: "count == %d", expected), object: badges)
      _ = XCTWaiter.wait(for: [counted], timeout: 10)
      XCTAssertEqual(
        badges.count, expected, "Keeper badges of Photo \(index + 1)", file: file, line: line)
    }
  }
}
