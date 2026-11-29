import XCTest

/// The app under each Access to the library (spec 0001, Access to the
/// library). On the Stand-ins, the alert that asks for Access and the picker
/// of the selected Photos are the Stand-ins' own, which the app presents in
/// place of iOS's.
final class AccessScreenTests: XCTestCase {
  /// The purpose string of the app's Info.plist, which iOS's alert shows,
  /// and so does the Stand-ins'.
  private static let purposeString =
    "Photo Dup Cleaner looks through the photos on this iPhone to find duplicates. "
    + "They never leave your device."

  private static let limitedAccessNote = "Limited access: only the Photos you selected are scanned."
  private static let noAccessTitle = "No Access to Photos"
  private static let noAccessExplanation =
    "Photo Dup Cleaner cannot scan anything without access to your photos. "
    + "You can change this in Settings."

  override func setUp() {
    continueAfterFailure = false
  }

  @MainActor
  func testTheFirstScanAsksForFullAccessAndOnceTheUserGrantsItScansTheLibrary() {
    let app = XCUIApplication.onStandIns(fixture: "small", access: "not-yet-asked")
    app.launch()

    let scan = app.buttons["Scan"]
    XCTAssertTrue(scan.waitForExistence(timeout: 10))
    XCTAssertTrue(app.staticTexts["No Clusters Yet"].exists)
    // Time enough for a request at launch to show.
    XCTAssertFalse(app.alerts.firstMatch.waitForExistence(timeout: 2))
    screenshot("12-not-yet-asked-the-app-asks-for-nothing-at-launch")

    scan.tap()
    let alert = app.alerts.firstMatch
    XCTAssertTrue(alert.waitForExistence(timeout: 5))
    XCTAssertTrue(alert.staticTexts[Self.purposeString].exists)
    XCTAssertTrue(alert.buttons["Allow Full Access"].exists)
    screenshot("13-the-first-scan-asks-for-full-access-with-the-purpose-string")

    alert.buttons["Allow Full Access"].tap()
    XCTAssertTrue(app.staticTexts["12 of 12 Photos analyzed"].waitForExistence(timeout: 30))
    XCTAssertFalse(app.staticTexts[Self.limitedAccessNote].exists)
    screenshot("14-with-full-access-granted-the-scan-analyzes-the-library")
  }

  @MainActor
  func testLimitedAccessSaysOnlyTheSelectedPhotosAreScannedAndThePickerChangesWhich() {
    let app = XCUIApplication.onStandIns(fixture: "limited")
    app.launch()

    let note = app.staticTexts[Self.limitedAccessNote]
    XCTAssertTrue(note.waitForExistence(timeout: 10))
    let change = app.buttons["Change Selected Photos"]
    XCTAssertTrue(change.exists)
    screenshot("15-limited-access-says-only-the-selected-photos-are-scanned")

    // The button presents the picker before the first Scan too, over the
    // empty state.
    change.tap()
    XCTAssertTrue(app.navigationBars["Select Photos"].waitForExistence(timeout: 5))
    app.buttons["Done"].tap()
    XCTAssertTrue(note.waitForExistence(timeout: 5))

    app.buttons["Scan"].tap()
    XCTAssertTrue(app.staticTexts["5 of 5 Photos analyzed"].waitForExistence(timeout: 30))
    XCTAssertTrue(note.exists)
    XCTAssertTrue(change.exists)
    screenshot("16-under-limited-access-a-scan-analyzes-the-selected-photos")

    change.tap()
    XCTAssertTrue(app.navigationBars["Select Photos"].waitForExistence(timeout: 5))
    XCTAssertTrue(app.buttons["limited-5"].isSelected)
    let unselected = app.buttons["limited-6"]
    XCTAssertFalse(unselected.isSelected)
    unselected.tap()
    XCTAssertTrue(unselected.isSelected)
    screenshot("17-the-picker-changes-the-selected-photos")

    app.buttons["Done"].tap()
    XCTAssertTrue(note.waitForExistence(timeout: 5))
    app.buttons["Scan"].tap()
    XCTAssertTrue(app.staticTexts["6 of 6 Photos analyzed"].waitForExistence(timeout: 30))
    screenshot("18-the-next-scan-analyzes-the-photos-now-selected")
  }

  @MainActor
  func testDeniedAccessExplainsThatNothingCanBeScannedAndOpensSettings() {
    checkTheScreenWithoutAccess(
      "denied",
      screenshots: (
        "19-denied-access-explains-why-nothing-is-scanned",
        "20-denied-access-opens-settings-from-the-app"
      ))
  }

  @MainActor
  func testRestrictedAccessExplainsThatNothingCanBeScannedAndOpensSettings() {
    checkTheScreenWithoutAccess(
      "restricted",
      screenshots: (
        "21-restricted-access-explains-why-nothing-is-scanned",
        "22-restricted-access-opens-settings-from-the-app"
      ))
  }

  /// Launches the app with the Access named, denied or restricted, and checks
  /// that its screen explains that nothing can be scanned, offers no Scan,
  /// and opens Settings, keeping a screenshot of each.
  ///
  /// The app opens Settings with `UIApplication.openSettingsURLString`, which
  /// Apple documents to show the app's own settings. The simulator of iOS
  /// 26.3 shows Settings at its root instead, though the app has a page
  /// there, so the test asserts that Settings came to the foreground from the
  /// app, by the link back to the app in the status bar, and not which page
  /// it shows (`docs/research/vision-photokit-swiftdata-in-tests.md`); the
  /// page itself is for the User's checklist on the iPhone (`docs/setup.md`).
  /// It keeps a screenshot of that link alone, since the root of Settings
  /// shows the Apple Account the simulator is signed in to, which no test
  /// seeded.
  @MainActor
  private func checkTheScreenWithoutAccess(
    _ access: String, screenshots: (explained: String, settings: String)
  ) {
    let app = XCUIApplication.onStandIns(fixture: "small", access: access)
    app.launch()

    XCTAssertTrue(app.staticTexts[Self.noAccessTitle].waitForExistence(timeout: 10))
    XCTAssertTrue(app.staticTexts[Self.noAccessExplanation].exists)
    XCTAssertFalse(app.buttons["Scan"].exists)
    XCTAssertFalse(app.staticTexts["No Clusters Yet"].exists)
    screenshot(screenshots.explained)

    app.buttons["Open Settings"].tap()
    let settings = XCUIApplication(bundleIdentifier: "com.apple.Preferences")
    XCTAssertTrue(settings.wait(for: .runningForeground, timeout: 10))
    let backToTheApp = XCUIApplication(bundleIdentifier: "com.apple.springboard")
      .buttons["Return to Photo Dup Cleaner"]
    XCTAssertTrue(backToTheApp.waitForExistence(timeout: 10))
    XCTAssertTrue(settings.navigationBars.firstMatch.waitForExistence(timeout: 10))
    screenshot(screenshots.settings, of: backToTheApp)
    settings.terminate()
  }
}
