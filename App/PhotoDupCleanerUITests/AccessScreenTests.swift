import XCTest

/// The app under each Access to the library (spec 0001, Access to the
/// library). On the Stand-ins, the alert that asks for Access, the picker of
/// the selected Photos and the app's page in Settings are the Stand-ins' own,
/// which the app presents in place of iOS's.
final class AccessScreenTests: XCTestCase {
  private static let standInsAlertTitle =
    "Stand-in: “Photo Cleaner” Would Like to Access Your Photos"
  private static let limitedAccessNote =
    "Limited access: Photo Cleaner looks through only the photos you selected."
  private static let noAccessExplanation =
    "Photo Cleaner cannot find similar photos without access to your photos. "
    + "You can change this in Settings."
  private static let standInsSettingsPage =
    "The Stand-ins’ page of the app in Settings, in place of iOS’s, "
    + "which changes the real library’s Access."
  private static let restrictedInSettings =
    "Restricted, such as by Screen Time, so you cannot change it here."

  override func setUp() {
    continueAfterFailure = false
  }

  @MainActor
  func testTheFirstScanAsksForFullAccessAndOnceTheUserGrantsItScansTheLibrary() {
    let app = XCUIApplication.onStandIns(fixture: "small", access: "not-yet-asked")
    app.launch()

    XCTAssertTrue(app.findSimilarPhotos.waitForExistence(timeout: 10))
    XCTAssertTrue(app.noSimilarPhotosYet.exists)
    // Time enough for a request at launch to show.
    XCTAssertFalse(app.alerts.firstMatch.waitForExistence(timeout: 2))
    screenshot("15-not-yet-asked-the-app-asks-for-nothing-at-launch")

    app.startAScan()
    let alert = app.alerts.firstMatch
    XCTAssertTrue(alert.waitForExistence(timeout: 5))
    XCTAssertTrue(alert.staticTexts[Self.standInsAlertTitle].exists)
    XCTAssertTrue(alert.staticTexts[XCUIApplication.purposeString].exists)
    XCTAssertTrue(alert.buttons["Allow Full Access"].exists)
    screenshot("16-the-first-scan-asks-for-full-access-with-the-apps-name-and-purpose-string")

    alert.buttons["Allow Full Access"].tap()
    app.assertTheScanEnds(analyzing: 12, of: 12)
    XCTAssertFalse(app.staticTexts[Self.limitedAccessNote].exists)
    screenshot("17-with-full-access-granted-the-scan-analyzes-the-library")
  }

  @MainActor
  func testLimitedAccessSaysTheAppLooksThroughOnlyTheSelectedPhotosAndThePickerChangesWhich() {
    let app = XCUIApplication.onStandIns(fixture: "limited")
    app.launch()

    let note = app.staticTexts[Self.limitedAccessNote]
    XCTAssertTrue(note.waitForExistence(timeout: 10))
    let change = app.buttons["Change Selected Photos"]
    XCTAssertTrue(change.exists)
    screenshot("18-limited-access-says-the-app-looks-through-only-the-selected-photos")

    // The button presents the picker before the first Scan too, over the
    // empty state.
    change.tap()
    XCTAssertTrue(app.navigationBars["Select Photos"].waitForExistence(timeout: 5))
    app.buttons["Done"].tap()
    XCTAssertTrue(note.waitForExistence(timeout: 5))

    app.startAScan()
    app.assertTheScanEnds(analyzing: 5, of: 5)
    XCTAssertTrue(note.exists)
    XCTAssertTrue(change.exists)
    screenshot("19-under-limited-access-a-scan-analyzes-the-selected-photos")

    change.tap()
    XCTAssertTrue(app.navigationBars["Select Photos"].waitForExistence(timeout: 5))
    XCTAssertTrue(app.buttons["limited-5"].isSelected)
    let unselected = app.buttons["limited-6"]
    XCTAssertFalse(unselected.isSelected)
    unselected.tap()
    XCTAssertTrue(unselected.isSelected)
    screenshot("20-the-picker-changes-the-selected-photos")

    app.buttons["Done"].tap()
    XCTAssertTrue(note.waitForExistence(timeout: 5))
    app.startAScan()
    app.assertTheScanEnds(analyzing: 6, of: 6)
    screenshot("21-the-next-scan-analyzes-the-photos-now-selected")
  }

  @MainActor
  func testDeniedAccessSaysThatTheAppCannotFindSimilarPhotosAndOpensItsPageInSettings() {
    let app = launchWithoutAccess(
      "denied", screenshot: "22-denied-access-says-that-the-app-cannot-find-similar-photos")

    openTheAppsPageInSettings(in: app)
    XCTAssertTrue(app.buttons["None"].isSelected)
    XCTAssertFalse(app.buttons["Limited Access"].isSelected)
    let full = app.buttons["Full Access"]
    XCTAssertFalse(full.isSelected)
    screenshot("23-denied-access-opens-the-apps-page-in-settings")

    full.tap()
    XCTAssertTrue(full.isSelected)
    app.buttons["Done"].tap()
    XCTAssertTrue(app.findSimilarPhotos.waitForExistence(timeout: 5))
    XCTAssertTrue(app.noSimilarPhotosYet.exists)
    XCTAssertFalse(app.noAccessToPhotos.exists)
    screenshot("24-with-full-access-chosen-in-settings-the-app-offers-the-scan")

    app.startAScan()
    app.assertTheScanEnds(analyzing: 12, of: 12)
  }

  @MainActor
  func testRestrictedAccessSaysThatTheAppCannotFindSimilarPhotosAndOpensItsPageInSettings() {
    let app = launchWithoutAccess(
      "restricted", screenshot: "25-restricted-access-says-that-the-app-cannot-find-similar-photos")

    openTheAppsPageInSettings(in: app)
    XCTAssertTrue(app.staticTexts[Self.restrictedInSettings].exists)
    XCTAssertFalse(app.buttons["None"].exists)
    XCTAssertFalse(app.buttons["Full Access"].exists)
    screenshot("26-restricted-access-opens-the-apps-page-in-settings")

    app.buttons["Done"].tap()
    XCTAssertTrue(app.noAccessToPhotos.waitForExistence(timeout: 5))
    XCTAssertFalse(app.findSimilarPhotos.exists)
  }

  /// The Reviewed tab tells the User without Access what the Similar Photos
  /// tab does (spec 0003, user story 24), and its "Open Settings" opens the
  /// app's page in Settings too.
  @MainActor
  func testWithoutAccessTheReviewedTabExplainsThatTheAppCannotFindSimilarPhotos() {
    let app = launchWithoutAccess("denied")

    app.goToTheReviewedTab()

    XCTAssertTrue(app.noAccessToPhotos.waitForExistence(timeout: 10))
    XCTAssertTrue(app.staticTexts[Self.noAccessExplanation].exists)
    XCTAssertFalse(app.noReviewedPhotoGroups.exists)
    XCTAssertFalse(app.deleteButton.exists)
    app.assertTheTabBar(selecting: .reviewed)
    screenshot(
      "711-without-access-the-reviewed-tab-explains-that-the-app-cannot-find-similar-photos")
    openTheAppsPageInSettings(in: app)
    XCTAssertTrue(app.buttons["None"].isSelected)
  }

  /// Launches the app with the Access named, denied or restricted, and checks
  /// that its Similar Photos tab says that it cannot find similar photos and
  /// offers no Scan, keeping a screenshot of it under the name given, where
  /// one is.
  @MainActor
  private func launchWithoutAccess(
    _ access: String, screenshot name: String? = nil
  ) -> XCUIApplication {
    let app = XCUIApplication.onStandIns(fixture: "small", access: access)
    app.launch()

    XCTAssertTrue(app.noAccessToPhotos.waitForExistence(timeout: 10))
    XCTAssertTrue(app.staticTexts[Self.noAccessExplanation].exists)
    XCTAssertFalse(app.findSimilarPhotos.exists)
    XCTAssertFalse(app.noSimilarPhotosYet.exists)
    app.assertTheTabBar(selecting: .similarPhotos)
    if let name { screenshot(name) }
    return app
  }

  /// Taps "Open Settings", and checks that the app's page in Settings shows,
  /// with the Access the Stand-ins' library has: on the Stand-ins, their own
  /// page, since the simulator's Settings follows no link to a page
  /// (`docs/research/vision-photokit-swiftdata-in-tests.md`). iOS's page is
  /// for the User's checklist on the iPhone (`docs/setup.md`, section 4).
  @MainActor
  private func openTheAppsPageInSettings(in app: XCUIApplication) {
    app.buttons["Open Settings"].tap()
    XCTAssertTrue(app.navigationBars["Photo Cleaner"].waitForExistence(timeout: 5))
    XCTAssertTrue(app.staticTexts[Self.standInsSettingsPage].exists)
  }
}
