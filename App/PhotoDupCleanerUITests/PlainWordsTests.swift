import XCTest

// The words on the app's screens (spec 0002, user stories 7 to 9): no screen
// shows a technical word or number, such as Cluster, Distance, score,
// confidence or analysis. Each test walks through screens as the User would,
// and reads every text, button and value the app shows on each.
final class PlainWordsTests: XCTestCase {
  /// What no screen shows, as a regular expression that finds a word that
  /// starts with one of these, whatever its case.
  private static let technicalWords =
    "(?i)\\b(cluster|distance|scor|confiden|analy[sz]|rank|pair|time gap|near miss)"

  /// The components of the score, which only the sliders of their weights on
  /// the Calibration panel name.
  private static let components = "(?i)\\b(face quality|sharpness|aesthetics|pixel count)"

  override func setUp() {
    continueAfterFailure = false
  }

  /// On the copies-far-apart Fixture, whose one Photo Group is its second
  /// Photo and two copies of it, and then on the library with a third copy
  /// (`Fixture.copiesFarApartWithAnotherCopy`), which changes that Photo Group
  /// since the User's Decision. The Stand-ins hold each launch's first Scan
  /// once it is done with four Photos.
  @MainActor
  func testNoScreenShowsATechnicalWordOrNumber() throws {
    let app = XCUIApplication.onStandIns(fixture: "copies-far-apart", holdingTheScanAfter: 4)
    app.launch()
    try assertPlainWords(showing: "No Similar Photos Yet", in: app)

    app.findSimilarPhotos.tap()
    XCTAssertTrue(app.photosChecked("4", of: 8).waitForExistence(timeout: 30))
    try assertPlainWords(showing: "Looking through your photos…", in: app)
    app.buttons["Cancel"].tap()
    try assertPlainWords(showing: "Cancelled", in: app)

    app.scanUntilItIsComplete(photos: 8)
    try assertPlainWords(showing: "8 of 8 photos checked", in: app)
    app.photoGroups.firstMatch.tap()
    app.assertThePhotoGroupScreenShows(photos: 3, tier: "Duplicate")
    try assertPlainWords(showing: "Keep", in: app)
    screenshot("92-a-photo-group-without-a-technical-word-or-number")

    // The User tries to stop keeping the only Keeper, and keeps a second one.
    app.rankedPhotos.element(boundBy: 0).thumbnails.firstMatch.tap()
    try assertPlainWords(showing: "Keep at Least One Photo", in: app)
    app.alerts.buttons["OK"].tap()
    app.rankedPhotos.element(boundBy: 1).thumbnails.firstMatch.tap()
    XCTAssertTrue(
      app.rankedPhotos.element(boundBy: 1).keeperBadges.firstMatch.waitForExistence(timeout: 10))

    app.rankedPhotos.element(boundBy: 0).thumbnails.firstMatch.press(forDuration: 1)
    XCTAssertTrue(app.images["Original"].waitForExistence(timeout: 30))
    try assertPlainWords(showing: "Photo", in: app)
    app.buttons["Close"].tap()
    XCTAssertTrue(app.navigationBars["3 photos"].waitForExistence(timeout: 10))
    app.navigationBars.buttons["Similar Photos"].tap()

    openTheCalibrationPanel(in: app)
    try assertPlainWords(showing: "Similar threshold", except: Self.components, in: app)
    pullUpThePanel(in: app)
    app.scrollDown(to: app.switches["Group screenshots"])
    app.swipeUp()
    try assertPlainWords(showing: "Group screenshots", except: Self.components, in: app)
    screenshot("93-the-calibration-panel-without-the-near-misses")
    app.terminate()

    app.launchAgainOnItsStore(onFixture: "copies-far-apart-with-another-copy")
    XCTAssertTrue(app.findSimilarPhotos.waitForExistence(timeout: 10))
    app.findSimilarPhotos.tap()
    XCTAssertTrue(app.lookingThroughThePhotos.waitForExistence(timeout: 10))
    app.buttons["Cancel"].tap()
    app.scanUntilItIsComplete(photos: 9)
    try assertPlainWords(showing: "Changed since your choice", in: app)
    app.photoGroups.firstMatch.tap()
    app.assertThePhotoGroupScreenShows(photos: 4, tier: "Duplicate")
    try assertPlainWords(showing: "Changed since your choice", in: app)
  }

  @MainActor
  func testNoScreenOfLimitedDeniedOrRestrictedAccessShowsATechnicalWord() throws {
    for (access, shown) in [
      ("limited", "Change Selected Photos"), ("denied", "No Access to Photos"),
      ("restricted", "No Access to Photos"),
    ] {
      let app = XCUIApplication.onStandIns(fixture: "limited", access: access)
      app.launch()
      try assertPlainWords(showing: shown, in: app)
      app.terminate()
    }
  }

  /// Waits until a text or a button of the screen reads as given, and asserts
  /// that nothing the app shows holds one of the technical words, nor a
  /// component's name, unless `exception` is their expression.
  @MainActor
  private func assertPlainWords(
    showing label: String, except exception: String? = nil, in app: XCUIApplication,
    file: StaticString = #filePath, line: UInt = #line
  ) throws {
    let expected = app.descendants(matching: .any).matching(
      NSPredicate(format: "label == %@", label))
    XCTAssertTrue(
      expected.firstMatch.waitForExistence(timeout: 10), "no “\(label)”", file: file, line: line)
    let shown = Self.everythingShown(in: try app.snapshot())
    XCTAssertTrue(shown.contains(label), "\(shown)", file: file, line: line)
    for words in [Self.technicalWords, Self.components] where words != exception {
      XCTAssertEqual(
        shown.filter { $0.range(of: words, options: .regularExpression) != nil }, [], file: file,
        line: line)
    }
  }

  /// The labels, titles and values of the element and of everything in it.
  @MainActor
  private static func everythingShown(in element: any XCUIElementSnapshot) -> [String] {
    [element.label, element.title, element.value as? String ?? ""].filter { !$0.isEmpty }
      + element.children.flatMap(everythingShown)
  }
}
