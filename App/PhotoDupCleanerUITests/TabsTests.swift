import XCTest

/// The tab bar and its two tabs, Similar Photos and Reviewed (spec 0003, The
/// tab bar): always both, without a badge, each launch on Similar Photos,
/// each with its own screens, and the Settings from either. Most run on the
/// reviewed Fixture (`launchedOnTheReviewedPhotoGroups()`), whose Photo Group
/// to review keeps both its favorite copies, and whose newest reviewed one
/// keeps its favorite copy alone.
final class TabsTests: XCTestCase {
  override func setUp() {
    continueAfterFailure = false
  }

  @MainActor
  func testBeforeTheFirstScanTheTabBarShowsBothTabsAndTheReviewedTabSaysWhatShowsThere() {
    let app = XCUIApplication.onStandIns(fixture: "small")
    app.launch()

    XCTAssertTrue(app.noSimilarPhotosYet.waitForExistence(timeout: 10))
    app.assertTheTabBar(selecting: "Similar Photos")
    screenshot("703-before-the-first-scan-the-tab-bar-shows-both-tabs")

    app.goToTheReviewedTab()

    XCTAssertTrue(app.noReviewedGroups.waitForExistence(timeout: 10))
    XCTAssertTrue(app.whatShowsOnTheReviewedTab.exists)
    XCTAssertEqual(app.photoGroups.count, 0)
    XCTAssertFalse(app.deleteButton.exists)
    XCTAssertFalse(app.findSimilarPhotos.exists)
    app.assertTheTabBar(selecting: "Reviewed")
    screenshot("704-without-a-reviewed-photo-group-the-reviewed-tab-says-what-shows-there")
  }

  /// The app does not keep the tab selected: a launch after the User left it
  /// on the Reviewed tab opens on Similar Photos.
  @MainActor
  func testEachLaunchOpensOnTheSimilarPhotosTab() {
    let app = launchedOnTheReviewedPhotoGroups()
    app.goToTheReviewedTab()
    app.terminate()

    app.launchAgainOnItsStore()

    app.assertTheTabLists([3])
    app.assertTheTabBar(selecting: "Similar Photos")
    XCTAssertTrue(app.navigationBars["Similar Photos"].exists)
    screenshot("705-each-launch-opens-on-the-similar-photos-tab")
  }

  @MainActor
  func testEachTabKeepsThePhotoGroupOpenedInItWhileTheUserLooksAtTheOther() {
    let app = launchedOnTheReviewedPhotoGroups()
    app.openPhotoGroup(0, photos: 3)
    XCTAssertEqual(app.grid.keepMarks.count, 2)
    app.goToTheReviewedTab()
    app.assertTheTabLists([3, 3])
    app.openPhotoGroup(0, photos: 3)
    XCTAssertTrue(app.backToReviewed.exists)
    XCTAssertEqual(app.grid.keepMarks.count, 1)
    screenshot("706-a-photo-group-opened-on-the-reviewed-tab")

    app.goToTheSimilarPhotosTab()

    app.assertThePhotoGroupScreenShows(photos: 3)
    XCTAssertTrue(app.backToSimilarPhotos.exists)
    XCTAssertEqual(app.grid.keepMarks.count, 2)
    screenshot("707-the-similar-photos-tab-keeps-the-photo-group-opened-in-it")

    app.goToTheReviewedTab()

    app.assertThePhotoGroupScreenShows(photos: 3)
    XCTAssertTrue(app.backToReviewed.exists)
    XCTAssertEqual(app.grid.keepMarks.count, 1)
    screenshot("708-the-reviewed-tab-keeps-the-photo-group-opened-in-it")
  }

  @MainActor
  func testTheSettingsOpenFromTheGearOfBothTabs() {
    let app = launchedOnTheReviewedPhotoGroups()

    openTheSettings(in: app)
    screenshot("709-the-settings-open-from-the-similar-photos-tab")
    closeTheSettings(in: app)
    app.goToTheReviewedTab()
    openTheSettings(in: app, on: "Reviewed")
    screenshot("710-the-settings-open-from-the-reviewed-tab")
    closeTheSettings(in: app, on: "Reviewed")

    app.assertTheTabBar(selecting: "Reviewed")
    app.assertTheTabLists([3, 3])
  }
}
