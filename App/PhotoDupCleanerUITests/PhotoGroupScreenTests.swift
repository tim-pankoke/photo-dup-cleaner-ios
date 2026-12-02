import XCTest

final class PhotoGroupScreenTests: XCTestCase {
  override func setUp() {
    continueAfterFailure = false
  }

  /// The one Photo Group of the copies-far-apart Fixture: its second Photo,
  /// and the copies of it saved again three months and a year later.
  @MainActor
  func testTappingThePhotoGroupOfThreeCopiesShowsItsThreePhotosAndWhichToKeep() {
    let app = XCUIApplication.onStandIns(fixture: "copies-far-apart")
    app.launch()
    app.scanUntilItIsComplete(photos: 8)
    let photoGroup = app.photoGroups.firstMatch
    XCTAssertTrue(photoGroup.waitForExistence(timeout: 10))

    photoGroup.tap()

    app.assertThePhotoGroupScreenShows(photos: 3, tier: "Duplicate")
    for index in 0..<3 {
      assertRankedPhoto(
        app.rankedPhotos.element(boundBy: index), isKeeper: index == 0, status: [])
    }
    screenshot("40-the-photo-group-screen-shows-its-photos-and-which-to-keep")
  }

  /// The Photo Groups of the series Fixture, newest first: its series of four
  /// shots, and its first Photo with its copy.
  @MainActor
  func testTappingEachPhotoGroupInTheListOpensItsOwnScreen() {
    let app = XCUIApplication.onStandIns(fixture: "series")
    app.launch()
    app.scanUntilItIsComplete(photos: 12)
    XCTAssertTrue(app.photoGroups.element(boundBy: 1).waitForExistence(timeout: 10))

    app.photoGroups.element(boundBy: 1).tap()

    app.assertThePhotoGroupScreenShows(photos: 2, tier: "Duplicate")

    app.navigationBars.buttons["Similar Photos"].tap()
    XCTAssertTrue(app.photoGroups.firstMatch.waitForExistence(timeout: 10))
    app.photoGroups.firstMatch.tap()

    app.assertThePhotoGroupScreenShows(photos: 4, tier: "Similar")
    screenshot("41-a-similar-photo-group-shows-its-shots")
  }

  /// The Stand-ins hold each Scan of the copies-far-apart Fixture once it is
  /// done with its first seven Photos, which hold its second Photo and the
  /// copy saved three months later, and not the copy saved a year later.
  /// The first launch cancels its Scan there, so that the next one shows the
  /// Photo Group of the two at launch, and its Scan, held where it has only
  /// the last copy left to analyze, keeps that Photo Group in the list while
  /// it runs. The trip to the background pauses the Scan and ends the hold,
  /// and the return resumes it, which adds the last copy to the Photo Group.
  @MainActor
  func testAPhotoGroupOpenedWhileAScanRunsShowsThePhotoTheScanAddsToIt() {
    let app = XCUIApplication.onStandIns(fixture: "copies-far-apart", holdingTheScanAfter: 7)
    app.launch()
    XCTAssertTrue(app.findSimilarPhotos.waitForExistence(timeout: 10))
    app.findSimilarPhotos.tap()
    XCTAssertTrue(app.photosChecked("7", of: 8).waitForExistence(timeout: 30))
    app.buttons["Cancel"].tap()
    XCTAssertTrue(app.staticTexts["Cancelled"].waitForExistence(timeout: 10))
    app.terminate()
    app.launchAgainOnItsStore()
    XCTAssertTrue(app.photoGroups.firstMatch.waitForExistence(timeout: 10))
    app.findSimilarPhotos.tap()
    XCTAssertTrue(app.lookingThroughThePhotos.waitForExistence(timeout: 30))
    XCTAssertTrue(app.photosChecked("7", of: 8).waitForExistence(timeout: 30))

    app.photoGroups.firstMatch.tap()

    app.assertThePhotoGroupScreenShows(photos: 2, tier: "Duplicate")
    screenshot("42-a-photo-group-opened-while-a-scan-runs")

    sendToTheBackground(app)
    app.activate()

    XCTAssertTrue(app.wait(for: .runningForeground, timeout: 10))
    app.assertThePhotoGroupScreenShows(photos: 3, tier: "Duplicate")
    screenshot("43-the-photo-group-screen-shows-the-photo-the-scan-added-to-its-photo-group")
  }

  /// The second of the three Photo Groups of the favorites-and-edited
  /// Fixture: its second Photo, a copy saved again a week later and edited,
  /// and a copy saved again a month later, smaller, and marked a favorite.
  /// They rank in the reverse of that order, though the favorite is the
  /// smallest.
  @MainActor
  func testTheFavoriteIsTheKeeperRankedAheadOfTheEditedCopy() {
    let app = XCUIApplication.onStandIns(fixture: "favorites-and-edited")
    app.launch()
    app.scanUntilItIsComplete(photos: 13)
    XCTAssertTrue(app.photoGroups.element(boundBy: 1).waitForExistence(timeout: 10))

    app.photoGroups.element(boundBy: 1).tap()

    app.assertThePhotoGroupScreenShows(photos: 3, tier: "Duplicate")
    assertRankedPhoto(app.rankedPhotos.element(boundBy: 0), isKeeper: true, status: ["Favorite"])
    assertRankedPhoto(app.rankedPhotos.element(boundBy: 1), isKeeper: false, status: ["Edited"])
    assertRankedPhoto(app.rankedPhotos.element(boundBy: 2), isKeeper: false, status: [])
    screenshot("44-the-favorite-is-the-keeper-ranked-ahead-of-the-edited-copy")
  }

  /// The newest of the three Photo Groups of the favorites-and-edited
  /// Fixture: its series of three shots, of which the third is edited, and
  /// ranks first.
  @MainActor
  func testTheEditedShotIsTheKeeperOfASeries() {
    let app = XCUIApplication.onStandIns(fixture: "favorites-and-edited")
    app.launch()
    app.scanUntilItIsComplete(photos: 13)
    XCTAssertTrue(app.photoGroups.firstMatch.waitForExistence(timeout: 10))

    app.photoGroups.firstMatch.tap()

    app.assertThePhotoGroupScreenShows(photos: 3, tier: "Similar")
    assertRankedPhoto(app.rankedPhotos.element(boundBy: 0), isKeeper: true, status: ["Edited"])
    for index in 1...2 {
      assertRankedPhoto(app.rankedPhotos.element(boundBy: index), isKeeper: false, status: [])
    }
    screenshot("45-the-edited-shot-is-the-keeper-of-its-series")
  }

  /// The oldest of the three Photo Groups of the favorites-and-edited
  /// Fixture: its first Photo and two copies of it, both marked favorites,
  /// the second saved again at 2016 × 1512. Both favorites are Keepers, and
  /// rank ahead of the first Photo, though it is larger than the smaller one
  /// (spec 0001, user story 43).
  @MainActor
  func testEveryFavoriteOfAPhotoGroupIsAKeeperThoughOneIsSmallerThanAPhotoNotKept() {
    let app = XCUIApplication.onStandIns(fixture: "favorites-and-edited")
    app.launch()
    app.scanUntilItIsComplete(photos: 13)
    XCTAssertTrue(app.photoGroups.element(boundBy: 2).waitForExistence(timeout: 10))

    app.photoGroups.element(boundBy: 2).tap()

    app.assertThePhotoGroupScreenShows(photos: 3, tier: "Duplicate")
    for index in 0...1 {
      assertRankedPhoto(
        app.rankedPhotos.element(boundBy: index), isKeeper: true, status: ["Favorite"])
    }
    assertRankedPhoto(app.rankedPhotos.element(boundBy: 2), isKeeper: false, status: [])
    screenshot("46-every-favorite-of-a-photo-group-is-a-keeper")
  }
}
