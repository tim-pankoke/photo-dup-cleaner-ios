import XCTest

/// The app on the simulator's Home Screen (spec 0002, The name and the icon).
final class HomeScreenTests: XCTestCase {
  override func setUp() {
    continueAfterFailure = false
  }

  /// The screenshot shows the icon with its name alone, since most others on
  /// the Home Screen are Apple's. The one beside it is the UI test runner's,
  /// whose long name reaches a little into it, so the screenshot leaves out
  /// its sides.
  @MainActor
  func testTheHomeScreenShowsTheAppAsPhotoCleanerWithItsIcon() throws {
    // XCTest installs the app as built when a test launches it, not before.
    let app = XCUIApplication.onStandIns(fixture: "small")
    app.launch()
    sendToTheBackground(app)

    let icon = XCUIApplication.springboard.icons["Photo Cleaner"]
    XCTAssertTrue(icon.waitForExistence(timeout: 10))
    XCTAssertTrue(icon.isHittable, "The Home Screen shows another page than the icon's")
    // The colors of two of its shapes (AppIcon.icon/Assets), which iOS's icon
    // for an app without its own lacks.
    let badge = try pixelCount(of: (0x2F, 0xC6, 0x6B), in: icon)
    XCTAssertGreaterThan(badge, 50, "The green of the badge")
    let sun = try pixelCount(of: (0xFF, 0xD3, 0x4D), in: icon)
    XCTAssertGreaterThan(sun, 50, "The yellow of the sun")
    screenshot(
      "90-the-home-screen-shows-photo-cleaner-with-its-icon", of: icon, withoutItsSides: 4)
  }
}
