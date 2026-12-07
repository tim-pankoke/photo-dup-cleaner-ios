import XCTest

// What the UI tests find of Keep, and how they check it: the Keep marks of
// the Photos that stay, in the Photo Groups list, on the Photo Group screen
// and in the full-screen view, the toggle that sets Keep, how the User makes
// one more Photo a Keeper, the Keepers the Photo Group screen shows, and the
// alerts that say why a Photo stays; and the Photo Groups of the Fixtures on
// whose screens the tests toggle Keep.

extension XCUIElement {
  /// The Keep marks it shows of the Photos that stay, each of which reads
  /// "Keep" and is selected: in a row of the list, the checkmark on the
  /// thumbnail of each Keeper; on the Photo Group screen, the Keep checkmark
  /// of each Keeper; in the full-screen view, its Keep button while the
  /// Photo it shows stays.
  @MainActor
  var keepMarks: XCUIElementQuery {
    descendants(matching: .any).matching(
      NSPredicate(format: "identifier == 'Keep' AND selected == YES"))
  }

  /// The button that toggles Keep of a Photo (`KeepToggle`): of a Photo of
  /// the Photo Group screen's grid, its Keep checkmark; in the full-screen
  /// view, its Keep button, of the Photo it shows. Each is selected while the
  /// Photo stays, and is one of `keepMarks` then.
  @MainActor
  var keepToggle: XCUIElement {
    buttons.matching(identifier: "Keep").firstMatch
  }
}

extension XCUIApplication {
  /// On the Photo Group screen, toggles Keep on the newest Photo of the grid
  /// that shows no Keep mark, one the Photo Group does not keep, which makes
  /// it a Keeper too, and waits until it shows its Keep mark. It fails where
  /// every Photo is a Keeper.
  @MainActor
  func keepTheNewestPhotoNotKept(file: StaticString = #filePath, line: UInt = #line) throws {
    let notKept = try XCTUnwrap(
      gridPhotos.allElementsBoundByIndex.first { $0.keepMarks.count == 0 },
      "every Photo is a Keeper", file: file, line: line)
    notKept.keepToggle.tap()
    XCTAssertTrue(
      notKept.keepMarks.firstMatch.waitForExistence(timeout: 10), "no Keep mark after the toggle",
      file: file, line: line)
  }

  /// The app launched on the Stand-ins with the copies-far-apart Fixture, or
  /// the Fixture named that holds its Photos, such as
  /// copies-far-apart-offline, once its Scan is complete, on the screen of
  /// its one Photo Group, of three Photos newest first: the copies of its
  /// second Photo saved again a year and three months later, each smaller,
  /// and the second Photo, the largest, which ranks first. It asserts that
  /// the Photo Group keeps that oldest Photo alone, as its Suggestion does.
  /// With `reducingMotion`, its screens move as under iOS's Reduce Motion
  /// (`reduceMotion()`).
  @MainActor
  static func launchedOnThePhotoGroupOfTheCopies(
    fixture: String = "copies-far-apart", reducingMotion: Bool = false,
    file: StaticString = #filePath, line: UInt = #line
  ) -> XCUIApplication {
    let app = onStandIns(fixture: fixture)
    if reducingMotion { app.reduceMotion() }
    app.launch()
    app.scanUntilItIsComplete(photos: 8, file: file, line: line)
    app.openPhotoGroup(0, photos: 3, file: file, line: line)
    assertKeepers([2], of: 3, in: app, file: file, line: line)
    return app
  }

  /// The app launched on the Stand-ins with the favorites-and-edited
  /// Fixture, once its Scan is complete, on the screen of the second of its
  /// three Photo Groups, of three Photos newest first: two copies of its
  /// first Photo, both marked favorites, the newer saved again two days
  /// after it, and the first Photo. It asserts that the Photo Group keeps
  /// both favorites, and not the first Photo, as its Suggestion does.
  @MainActor
  static func launchedOnThePhotoGroupOfTheFavorites(
    file: StaticString = #filePath, line: UInt = #line
  ) -> XCUIApplication {
    let app = onStandIns(fixture: "favorites-and-edited")
    app.launch()
    app.scanUntilItIsComplete(photos: 13, file: file, line: line)
    app.openPhotoGroup(1, photos: 3, file: file, line: line)
    assertKeepers([0, 1], of: 3, in: app, file: file, line: line)
    return app
  }
}

/// Asserts that the Photo Group screen's grid shows `count` Photos, and the
/// Keep mark on those at the positions given, newest first from 0, and on no
/// other. A tap on a Keep toggle toggles it in a task of its own, so it
/// waits until each Photo shows as many marks as it should, by their count
/// (`keepMarks`).
@MainActor
func assertKeepers(
  _ keepers: Set<Int>, of count: Int, in app: XCUIApplication, file: StaticString = #filePath,
  line: UInt = #line
) {
  XCTAssertTrue(
    app.gridPhotos.element(boundBy: count - 1).waitForExistence(timeout: 10), file: file,
    line: line)
  XCTAssertEqual(app.gridPhotos.count, count, file: file, line: line)
  for index in 0..<count {
    let marks = app.gridPhotos.element(boundBy: index).keepMarks
    let expected = keepers.contains(index) ? 1 : 0
    let counted = XCTNSPredicateExpectation(
      predicate: NSPredicate(format: "count == %d", expected), object: marks)
    _ = XCTWaiter.wait(for: [counted], timeout: 10)
    XCTAssertEqual(
      marks.count, expected, "Keep marks of Photo \(index + 1)", file: file, line: line)
  }
}

extension XCTestCase {
  /// Asserts that the app's alert titled as given shows, and says the
  /// message given, keeps a screenshot of it under the name given, or one in
  /// light and one in dark (`inLightAndDark(_:_:)`) where `inEitherAppearance`,
  /// and asserts that it is gone once the User taps OK: the alert that says
  /// why a Photo stays, on the Photo Group screen and in the full-screen view
  /// alike.
  @MainActor
  func assertTheAlert(
    _ title: String, says message: String, screenshot name: String,
    inEitherAppearance: Bool = false, in app: XCUIApplication, file: StaticString = #filePath,
    line: UInt = #line
  ) {
    let alert = app.alerts[title]
    XCTAssertTrue(
      alert.waitForExistence(timeout: 10), "no alert “\(title)”", file: file, line: line)
    XCTAssertTrue(
      alert.staticTexts[message].exists, "the alert says otherwise", file: file, line: line)
    if inEitherAppearance {
      inLightAndDark(file: file, line: line) { appearance in screenshot(name, in: appearance) }
    } else {
      screenshot(name)
    }
    alert.buttons["OK"].tap()
    XCTAssertTrue(alert.waitForNonExistence(timeout: 10), file: file, line: line)
  }

  /// Asserts that the alert that says why a favorite stays shows, keeps a
  /// screenshot of it under the name given, or one in light and one in dark
  /// where `inEitherAppearance`, and closes it.
  @MainActor
  func assertTheFavoriteStays(
    screenshot name: String, inEitherAppearance: Bool = false, in app: XCUIApplication,
    file: StaticString = #filePath, line: UInt = #line
  ) {
    assertTheAlert(
      "Favorites Are Always Kept",
      says:
        "This photo is a favorite. To stop keeping it, remove it from your favorites in Photos first.",
      screenshot: name, inEitherAppearance: inEitherAppearance, in: app, file: file, line: line)
  }

  /// Asserts that the alert that says why the last Keeper of a Photo Group
  /// stays shows, keeps a screenshot of it under the name given, and closes
  /// it.
  @MainActor
  func assertTheLastKeeperStays(
    screenshot name: String, in app: XCUIApplication, file: StaticString = #filePath,
    line: UInt = #line
  ) {
    assertTheAlert(
      "Keep at Least One Photo",
      says: "This is the only photo here marked Keep. Mark another one first.",
      screenshot: name, in: app, file: file, line: line)
  }
}
