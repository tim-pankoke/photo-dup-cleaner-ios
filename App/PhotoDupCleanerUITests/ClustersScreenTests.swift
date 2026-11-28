import XCTest

final class ClustersScreenTests: XCTestCase {
  override func setUp() {
    continueAfterFailure = false
  }

  @MainActor
  func testAScanOfTheSmallFixtureShowsItsProgressAndThenHowManyPhotosItAnalyzed() {
    let app = XCUIApplication.onStandIns(fixture: "small")
    app.launch()

    XCTAssertTrue(app.staticTexts["No Clusters Yet"].waitForExistence(timeout: 10))
    XCTAssertTrue(app.buttons["Scan"].exists)
    screenshot("01-before-the-first-scan")

    app.buttons["Scan"].tap()
    let progress = app.staticTexts.matching(
      NSPredicate(format: "label MATCHES %@", "([0-9]|1[01]) of 12")
    ).firstMatch
    XCTAssertTrue(progress.waitForExistence(timeout: 5))
    XCTAssertFalse(app.buttons["Scan"].exists)
    screenshot("02-a-scan-in-progress")

    XCTAssertTrue(app.staticTexts["12 of 12 Photos analyzed"].waitForExistence(timeout: 30))
    XCTAssertTrue(app.buttons["Scan"].exists)
    screenshot("03-after-the-scan")
  }

  @MainActor
  func testWithoutALaunchArgumentAScanFindsAnEmptyLibrary() {
    let app = XCUIApplication()
    app.launch()

    let scan = app.buttons["Scan"]
    XCTAssertTrue(scan.waitForExistence(timeout: 10))
    scan.tap()

    XCTAssertTrue(app.staticTexts["0 of 0 Photos analyzed"].waitForExistence(timeout: 10))
    screenshot("04-without-a-launch-argument")
  }
}
