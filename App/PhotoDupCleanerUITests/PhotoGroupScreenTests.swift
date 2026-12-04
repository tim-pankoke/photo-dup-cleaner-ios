import XCTest

final class PhotoGroupScreenTests: XCTestCase {
  override func setUp() {
    continueAfterFailure = false
  }

  /// The one Photo Group of the copies-far-apart Fixture, newest first: the
  /// copies of its second Photo saved again a year and three months later,
  /// each smaller, and the second Photo, its Keeper, which the Suggestion
  /// ranks first.
  @MainActor
  func testTappingThePhotoGroupOfThreeCopiesShowsItsThreePhotosNewestFirstAndWhichToKeep() {
    let app = XCUIApplication.onStandIns(fixture: "copies-far-apart")
    app.launch()
    app.scanUntilItIsComplete(photos: 8)
    let photoGroup = app.photoGroups.firstMatch
    XCTAssertTrue(photoGroup.waitForExistence(timeout: 10))

    photoGroup.tap()

    app.assertThePhotoGroupScreenShows(photos: 3)
    for index in 0..<3 {
      assertGridPhoto(
        app.gridPhotos.element(boundBy: index), isKeeper: index == 2, status: [])
    }
    screenshot("40-the-photo-group-screen-shows-its-photos-newest-first-and-which-to-keep")
  }

  /// The Photo Groups of the series Fixture, newest first: its first Photo
  /// with its copy saved a month later, and its series of four shots. The
  /// first shows its Photos newest first too: the copy, smaller, and the
  /// Photo it copies, its Keeper, which the Suggestion ranks first.
  @MainActor
  func testTappingEachPhotoGroupInTheListOpensItsOwnScreenWithItsPhotosNewestFirst() {
    let app = XCUIApplication.onStandIns(fixture: "series")
    app.launch()
    app.scanUntilItIsComplete(photos: 12)
    XCTAssertTrue(app.photoGroups.element(boundBy: 1).waitForExistence(timeout: 10))

    app.photoGroups.element(boundBy: 1).tap()

    app.assertThePhotoGroupScreenShows(photos: 4)
    screenshot("41-a-photo-group-of-a-series-shows-its-shots")

    app.backToSimilarPhotos.tap()
    XCTAssertTrue(app.photoGroups.firstMatch.waitForExistence(timeout: 10))
    app.photoGroups.firstMatch.tap()

    app.assertThePhotoGroupScreenShows(photos: 2)
    assertGridPhoto(app.gridPhotos.element(boundBy: 0), isKeeper: false, status: [])
    assertGridPhoto(app.gridPhotos.element(boundBy: 1), isKeeper: true, status: [])
    screenshot("39-a-photo-group-shows-its-photos-newest-first")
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
    app.startAScan()
    XCTAssertTrue(app.photosChecked("7", of: 8).waitForExistence(timeout: 30))
    app.buttons["Cancel"].tap()
    XCTAssertTrue(app.cancelled.waitForExistence(timeout: 10))
    app.terminate()
    app.launchAgainOnItsStore()
    XCTAssertTrue(app.photoGroups.firstMatch.waitForExistence(timeout: 10))
    app.startAScan()
    XCTAssertTrue(app.lookingThroughThePhotos.waitForExistence(timeout: 30))
    XCTAssertTrue(app.photosChecked("7", of: 8).waitForExistence(timeout: 30))

    app.photoGroups.firstMatch.tap()

    app.assertThePhotoGroupScreenShows(photos: 2)
    screenshot("42-a-photo-group-opened-while-a-scan-runs")

    sendToTheBackground(app)
    app.activate()

    XCTAssertTrue(app.wait(for: .runningForeground, timeout: 10))
    app.assertThePhotoGroupScreenShows(photos: 3)
    screenshot("43-the-photo-group-screen-shows-the-photo-the-scan-added-to-its-photo-group")
  }

  /// The newest of the three Photo Groups of the favorites-and-edited
  /// Fixture, newest first: a copy of its second Photo saved again a month
  /// later, smaller, and marked a favorite, a copy saved again a week later
  /// and edited, and the second Photo, taken on 1 June 2026 at 11:00 UTC.
  /// The favorite is the Keeper, though it is the smallest, and is marked
  /// Keep at once. Each Photo shows large, two side by side across the
  /// screen, its square at least 0.4 of the screen's width, with when it
  /// was taken and its resolution.
  @MainActor
  func testAPhotoGroupsScreenShowsItsPhotosLargeWithTheirDatesResolutionsAndAHeartOnTheFavorite() {
    let app = XCUIApplication.onStandIns(fixture: "favorites-and-edited")
    app.launch()
    app.scanUntilItIsComplete(photos: 13)
    XCTAssertTrue(app.photoGroups.firstMatch.waitForExistence(timeout: 10))

    app.photoGroups.firstMatch.tap()

    app.assertThePhotoGroupScreenShows(photos: 3)
    assertGridPhoto(
      app.gridPhotos.element(boundBy: 0), isKeeper: true, status: ["Favorite"],
      taken: Date(timeIntervalSince1970: 1_782_903_600), resolution: "1600 × 1200")
    assertGridPhoto(
      app.gridPhotos.element(boundBy: 1), isKeeper: false, status: ["Edited"],
      taken: Date(timeIntervalSince1970: 1_780_916_400), resolution: "4032 × 3024")
    assertGridPhoto(
      app.gridPhotos.element(boundBy: 2), isKeeper: false, status: [],
      taken: Date(timeIntervalSince1970: 1_780_311_600), resolution: "4032 × 3024")
    for index in 0..<3 {
      let thumbnail = app.gridPhotos.element(boundBy: index).thumbnails.firstMatch.frame
      XCTAssertGreaterThanOrEqual(
        min(thumbnail.width, thumbnail.height), app.frame.width * 0.4,
        "Photo \(index + 1) is not large")
    }
    screenshot(
      "44-a-photo-group-screen-shows-its-photos-large-with-dates-resolutions-and-the-favorites-heart"
    )
  }

  /// The oldest of the three Photo Groups of the favorites-and-edited
  /// Fixture: its series of three shots, newest first, of which the newest,
  /// the third, is edited, and ranks first.
  @MainActor
  func testTheEditedShotIsTheKeeperOfASeries() {
    let app = XCUIApplication.onStandIns(fixture: "favorites-and-edited")
    app.launch()
    app.scanUntilItIsComplete(photos: 13)
    XCTAssertTrue(app.photoGroups.element(boundBy: 2).waitForExistence(timeout: 10))

    app.photoGroups.element(boundBy: 2).tap()

    app.assertThePhotoGroupScreenShows(photos: 3)
    assertGridPhoto(app.gridPhotos.element(boundBy: 0), isKeeper: true, status: ["Edited"])
    for index in 1...2 {
      assertGridPhoto(app.gridPhotos.element(boundBy: index), isKeeper: false, status: [])
    }
    screenshot("45-the-edited-shot-is-the-keeper-of-its-series")
  }

  /// The second of the three Photo Groups of the favorites-and-edited
  /// Fixture, newest first: two copies of its first Photo, both marked
  /// favorites, saved again two days later at 2016 × 1512 and a day later,
  /// and the first Photo. Both favorites are Keepers, though the first Photo
  /// is larger than the smaller one (spec 0001, user story 43).
  @MainActor
  func testEveryFavoriteOfAPhotoGroupIsAKeeperThoughOneIsSmallerThanAPhotoNotKept() {
    let app = XCUIApplication.onStandIns(fixture: "favorites-and-edited")
    app.launch()
    app.scanUntilItIsComplete(photos: 13)
    XCTAssertTrue(app.photoGroups.element(boundBy: 1).waitForExistence(timeout: 10))

    app.photoGroups.element(boundBy: 1).tap()

    app.assertThePhotoGroupScreenShows(photos: 3)
    for index in 0...1 {
      assertGridPhoto(
        app.gridPhotos.element(boundBy: index), isKeeper: true, status: ["Favorite"])
    }
    assertGridPhoto(app.gridPhotos.element(boundBy: 2), isKeeper: false, status: [])
    screenshot("46-every-favorite-of-a-photo-group-is-a-keeper")
  }
}
