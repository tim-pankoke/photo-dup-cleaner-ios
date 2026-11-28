import XCTest

final class HomeScreenTests: XCTestCase {
  override func setUp() {
    continueAfterFailure = false
  }

  @MainActor
  func testTheHomeScreenShowsTheAppsName() {
    let app = XCUIApplication()
    app.launch()

    XCTAssertTrue(app.staticTexts["Photo Dup Cleaner"].waitForExistence(timeout: 10))
    screenshot("01-home")
  }
}
