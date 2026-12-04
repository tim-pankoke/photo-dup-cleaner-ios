import XCTest

// The words on the app's screens (spec 0002, user stories 7 to 9, and
// Settings): no screen shows a technical word, such as Cluster, Distance,
// score, confidence, analysis, threshold or Calibration, or a technical
// number, such as 0.213. Each test walks through screens as the User would,
// and reads every text, button and value the app shows on each.
final class PlainWordsTests: XCTestCase {
  /// What no screen shows, as a regular expression that finds a word that
  /// starts with one of these, whatever its case.
  private static let technicalWords =
    "(?i)\\b(cluster|distance|scor|confiden|analy[sz]|rank|pair|time gap|near miss|threshold|calibrat)"

  /// The components of the score, which only the sliders of their weights
  /// under Advanced name.
  private static let components = "(?i)\\b(face quality|sharpness|aesthetics|pixel count)"

  /// A number with decimals, as a Distance, a score or a threshold is, by
  /// either decimal mark, which only the sliders of the weights under
  /// Advanced show. It would find "3,000" too, but the Fixtures of these
  /// tests hold few Photos.
  private static let numbersWithDecimals = "[0-9][.,][0-9]"

  /// What Advanced alone shows.
  private static let underAdvanced = [components, numbersWithDecimals]

  override func setUp() {
    continueAfterFailure = false
  }

  /// On the copies-far-apart Fixture, whose one Photo Group is its second
  /// Photo and two copies of it, and then on the library with a third copy
  /// (`Fixture.copiesFarApartWithAnotherCopy`), which changes that Photo Group
  /// since the User's Decision. The Stand-ins hold each launch's first Scan,
  /// or Check, once it is done with four Photos.
  @MainActor
  func testNoScreenShowsATechnicalWordOrNumber() throws {
    let app = XCUIApplication.onStandIns(fixture: "copies-far-apart", holdingTheScanAfter: 4)
    app.launch()
    try assertPlainWords(showing: app.noSimilarPhotosYet, in: app)

    app.startAScan()
    XCTAssertTrue(app.photosChecked("4", of: 8).waitForExistence(timeout: 30))
    try assertPlainWords(showing: app.lookingThroughThePhotos, in: app)
    app.buttons["Cancel"].tap()
    try assertPlainWords(showing: app.cancelled, in: app)

    app.scanUntilItIsComplete(photos: 8)
    try assertPlainWords(showing: app.photosChecked("8", of: 8), in: app)
    app.photoGroups.firstMatch.tap()
    app.assertThePhotoGroupScreenShows(photos: 3)
    try assertPlainWords(showing: app.grid.keeperBadges.firstMatch, in: app)
    screenshot("92-a-photo-group-without-a-technical-word-or-number")

    // The User tries to stop keeping the only Keeper, the second Photo, the
    // oldest, last of the three, and keeps a second one.
    app.gridPhotos.element(boundBy: 2).thumbnails.firstMatch.tap()
    try assertPlainWords(showing: app.alerts["Keep at Least One Photo"], in: app)
    app.alerts.buttons["OK"].tap()
    app.gridPhotos.element(boundBy: 1).thumbnails.firstMatch.tap()
    XCTAssertTrue(
      app.gridPhotos.element(boundBy: 1).keeperBadges.firstMatch.waitForExistence(timeout: 10))

    app.gridPhotos.element(boundBy: 0).thumbnails.firstMatch.press(forDuration: 1)
    try assertPlainWords(showing: app.images["Original"], in: app)
    app.buttons["Close"].tap()
    XCTAssertTrue(app.navigationBars["3 photos"].waitForExistence(timeout: 10))
    app.backToSimilarPhotos.tap()

    openTheSettings(in: app)
    try assertPlainWords(showing: app.howSimilar, in: app)
    askToReset(in: app)
    try assertPlainWords(showing: app.questionToReset, in: app)
    answerTheQuestionToReset("Cancel", in: app)
    // The Settings, pulled up, show the whole of them.
    try assertPlainWords(showing: app.resetToDefaults, in: app)
    screenshot("93-the-settings-without-a-technical-word-or-number")
    openAdvanced(in: app)
    try assertPlainWords(
      showing: app.switches["Prefer edited photos"], except: Self.underAdvanced, in: app)
    screenshot("94-advanced-without-a-technical-word")
    app.terminate()

    app.launchAgainOnItsStore(onFixture: "copies-far-apart-with-another-copy")
    // The Check at launch, held at the third copy, until the trip to the
    // background pauses it and ends the hold, and the return continues it.
    try assertPlainWords(showing: app.checkingForChanges, in: app)
    sendToTheBackground(app)
    app.activate()
    try assertPlainWords(showing: app.changedSinceTheDecision, in: app)
    app.photoGroups.firstMatch.tap()
    app.assertThePhotoGroupScreenShows(photos: 4)
    try assertPlainWords(showing: app.changedSinceTheDecision, in: app)
  }

  @MainActor
  func testNoScreenOfLimitedDeniedOrRestrictedAccessShowsATechnicalWordOrNumber() throws {
    for access in ["limited", "denied", "restricted"] {
      let app = XCUIApplication.onStandIns(fixture: "limited", access: access)
      app.launch()
      try assertPlainWords(
        showing: access == "limited" ? app.buttons["Change Selected Photos"] : app.noAccessToPhotos,
        in: app)
      app.terminate()
    }
  }

  /// Waits until the screen shows the element given, and asserts that nothing
  /// the app shows holds one of the technical words, a component's name or a
  /// number with decimals, unless their expression is among `exceptions`.
  @MainActor
  private func assertPlainWords(
    showing element: XCUIElement, except exceptions: [String] = [], in app: XCUIApplication,
    file: StaticString = #filePath, line: UInt = #line
  ) throws {
    XCTAssertTrue(
      element.waitForExistence(timeout: 30), "\(element) does not show", file: file, line: line)
    let label = element.label
    let shown = Self.everythingShown(in: try app.snapshot())
    XCTAssertTrue(shown.contains(label), "no “\(label)” in \(shown)", file: file, line: line)
    for technical in [Self.technicalWords, Self.components, Self.numbersWithDecimals]
    where !exceptions.contains(technical) {
      XCTAssertEqual(
        shown.filter { $0.range(of: technical, options: .regularExpression) != nil }, [],
        file: file, line: line)
    }
  }

  /// The labels, titles and values of the element and of everything in it.
  @MainActor
  private static func everythingShown(in element: any XCUIElementSnapshot) -> [String] {
    [element.label, element.title, element.value as? String ?? ""].filter { !$0.isEmpty }
      + element.children.flatMap(everythingShown)
  }
}
