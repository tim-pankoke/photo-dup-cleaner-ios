import XCTest

final class FullScreenViewTests: XCTestCase {
  override func setUp() {
    continueAfterFailure = false
  }

  /// The newest Cluster of the series Fixture is its Similar Cluster of four
  /// shots, each 4032 × 3024, whose thumbnails are 512 × 384. The Stand-ins
  /// take five seconds for each Original (`Fixture.originalPace`), so the
  /// full-screen view shows its progress first.
  @MainActor
  func testALongPressOnAPhotoShowsItsOriginalFullScreenAndClosingReturnsToTheClusterScreen() {
    let app = XCUIApplication.onStandIns(fixture: "series")
    app.launch()
    app.scanUntilItIsComplete(photos: 12)
    XCTAssertTrue(app.clusters.firstMatch.waitForExistence(timeout: 10))
    app.clusters.firstMatch.tap()
    let clusterScreen = app.navigationBars["Similar Cluster"]
    XCTAssertTrue(clusterScreen.waitForExistence(timeout: 10))
    assertThumbnails(4, in: app.grid)

    app.grid.thumbnails.element(boundBy: 1).press(forDuration: 1)

    // At once, since the Original comes five seconds after the long press,
    // and `waitForExistence` first looks a second after it starts.
    let loading = app.activityIndicators.firstMatch
    XCTAssertTrue(
      loading.exists || loading.waitForExistence(timeout: 3), "no progress while the Original loads"
    )
    XCTAssertTrue(app.staticTexts["Loading the Original…"].exists)
    XCTAssertFalse(
      clusterScreen.isHittable, "the full-screen view does not cover the Cluster screen")
    screenshot("50-a-long-press-shows-the-photo-full-screen-while-its-original-loads")

    let original = app.images["Original"]
    XCTAssertTrue(original.waitForExistence(timeout: 10))
    XCTAssertFalse(loading.exists)
    // At its full size, and fitted to the screen's width, since it is wider
    // than tall.
    XCTAssertTrue(app.staticTexts["4032 × 3024"].exists)
    XCTAssertEqual(original.frame.width, app.frame.width, accuracy: 1)
    screenshot("51-the-full-screen-view-shows-the-original-at-full-quality")

    app.buttons["Close"].tap()

    XCTAssertTrue(clusterScreen.waitForExistence(timeout: 10))
    XCTAssertFalse(original.exists)
    assertThumbnails(4, in: app.grid)
    screenshot("52-closing-the-full-screen-view-returns-to-the-cluster-screen")
  }
}
