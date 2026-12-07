import XCTest

// The Keep mark as the User toggles Keep (spec 0006, The Keep mark), on the
// Photo Group screen and in the full-screen view, each in light and in dark,
// the device's appearance set by the test (`inLightAndDark(_:_:)`): as a
// toggle changes the mark, the mark pops, growing a little and settling with
// a spring, with a haptic; under Reduce Motion it changes without the pop,
// and the haptic stays. A mark that stays, for a favorite or the last Keeper,
// neither pops nor gives the haptic, and its alert says why as before. The
// pop and the haptic show in no screenshot: the tests check the mark each
// toggle ends on, once it has settled (`waitUntilItSettles(_:)`), green after
// a toggle on, with its checkmark in the label on keep, and empty after a
// toggle off.
final class KeepMarkTests: XCTestCase {
  override func setUp() {
    continueAfterFailure = false
  }

  @MainActor
  func testAToggleOnEndsOnTheGreenMarkAndAToggleOffOnTheEmptyOneOnBothScreens() {
    let app = XCUIApplication.launchedOnThePhotoGroupOfTheCopies()

    toggleKeepOnAndOff(
      in: app,
      screenshots: (
        "1030-the-keep-mark-after-a-toggle-on",
        "1031-the-full-screen-view-with-the-empty-keep-mark-after-a-toggle-off",
        "1032-the-full-screen-view-with-the-keep-mark-after-a-toggle-on",
        "1033-the-empty-keep-mark-after-a-toggle-off"
      ))
  }

  /// Under Reduce Motion, each toggle ends on the mark it ends on with the
  /// pop.
  @MainActor
  func testUnderReduceMotionEachToggleEndsOnTheMarkItEndsOnWithThePop() {
    let app = XCUIApplication.launchedOnThePhotoGroupOfTheCopies(reducingMotion: true)

    toggleKeepOnAndOff(
      in: app,
      screenshots: (
        "1036-under-reduce-motion-the-keep-mark-after-a-toggle-on",
        "1037-under-reduce-motion-the-full-screen-view-with-the-empty-keep-mark-after-a-toggle-off",
        "1038-under-reduce-motion-the-full-screen-view-with-the-keep-mark-after-a-toggle-on",
        "1039-under-reduce-motion-the-empty-keep-mark-after-a-toggle-off"
      ))
  }

  /// The second of the three Photo Groups of the favorites-and-edited
  /// Fixture, newest first: two copies of its first Photo, both marked
  /// favorites, which are its two Keepers, and the first Photo. The User
  /// toggles the second copy's mark, which stays green.
  @MainActor
  func testTheKeepMarkOfAFavoriteStaysAsItIsAfterARefusedToggle() {
    let app = XCUIApplication.launchedOnThePhotoGroupOfTheFavorites()
    let favorite = app.gridPhotos.element(boundBy: 1).keepToggle

    favorite.tap()

    assertTheFavoriteStays(
      screenshot: "1034-a-refused-toggle-of-a-favorite-says-why", inLightAndDark: true, in: app)
    assertKeepers([0, 1], of: 3, in: app)
    waitUntilItSettles(favorite)
    inLightAndDark { appearance in
      assertShows(.keep, in: appearance, on: favorite, atLeast: 0.1)
      screenshot("1035-the-keep-mark-of-a-favorite-after-a-refused-toggle", in: appearance)
    }
  }

  /// On the screen of the copies-far-apart Fixture's Photo Group, of three
  /// Photos newest first, whose Suggestion keeps the oldest alone, the User
  /// toggles Keep on the second Photo, the copy saved three months later;
  /// opens it full-screen, where it shows as a Keeper, with the green mark,
  /// as the view opens, and toggles Keep off and on again there; then, back
  /// on the Photo Group screen, toggles it off. Each toggle ends on its mark,
  /// of which it keeps a screenshot in light and in dark, under the names
  /// given in the order of the toggles: the green mark after a toggle on, and
  /// the empty one, without any green, after a toggle off. The full-screen
  /// view is dark in either appearance.
  @MainActor
  private func toggleKeepOnAndOff(
    in app: XCUIApplication, screenshots: (String, String, String, String),
    file: StaticString = #filePath, line: UInt = #line
  ) {
    let toggled = 1
    let checkmark = app.gridPhotos.element(boundBy: toggled).keepToggle

    checkmark.tap()

    assertKeepers([toggled, 2], of: 3, in: app, file: file, line: line)
    waitUntilItSettles(checkmark, file: file, line: line)
    inLightAndDark(file: file, line: line) { appearance in
      assertShows(.keep, in: appearance, on: checkmark, atLeast: 0.1, file: file, line: line)
      screenshot(screenshots.0, in: appearance)
    }

    app.openFullScreen(photo: toggled, file: file, line: line)

    assertFullScreenShowsTheCopies(photo: toggled, in: app, file: file, line: line)
    let keep = app.belowThePhoto.keepToggle
    XCTAssertTrue(keep.isSelected, "the Photo shown is no Keeper", file: file, line: line)
    assertShows(.keep, in: .dark, on: keep, atLeast: 0.02, file: file, line: line)
    assertShows(.labelOnKeep, in: .dark, on: keep, atLeast: 0.002, file: file, line: line)

    keep.tap()

    XCTAssertTrue(
      keep.wait(for: \.isSelected, toEqual: false, timeout: 10), "the Photo stays", file: file,
      line: line)
    waitUntilItSettles(keep, file: file, line: line)
    inLightAndDark(.darkInEither, file: file, line: line) { appearance in
      XCTAssertEqual(
        try? pixelCount(of: AppColor.keep.dark, in: keep), 0, "the empty mark is green",
        file: file, line: line)
      screenshot(screenshots.1, in: appearance)
    }

    keep.tap()

    XCTAssertTrue(
      keep.wait(for: \.isSelected, toEqual: true, timeout: 10), "the Photo is no Keeper",
      file: file, line: line)
    waitUntilItSettles(keep, file: file, line: line)
    inLightAndDark(.darkInEither, file: file, line: line) { appearance in
      assertShows(.keep, in: .dark, on: keep, atLeast: 0.02, file: file, line: line)
      assertShows(.labelOnKeep, in: .dark, on: keep, atLeast: 0.002, file: file, line: line)
      screenshot(screenshots.2, in: appearance)
    }

    app.closeTheFullScreenView(photos: 3, file: file, line: line)
    assertKeepers([toggled, 2], of: 3, in: app, file: file, line: line)

    checkmark.tap()

    assertKeepers([2], of: 3, in: app, file: file, line: line)
    waitUntilItSettles(checkmark, file: file, line: line)
    inLightAndDark(file: file, line: line) { appearance in
      XCTAssertEqual(
        try? pixelCount(of: AppColor.keep.in(appearance), in: checkmark), 0,
        "the empty mark is green", file: file, line: line)
      screenshot(screenshots.3, in: appearance)
    }
  }

  /// Waits until the element shows the same pixels in two screenshots in a
  /// row, as once the pop of the Keep mark on it has settled, and fails where
  /// it does not within ten seconds.
  @MainActor
  private func waitUntilItSettles(
    _ element: XCUIElement, file: StaticString = #filePath, line: UInt = #line
  ) {
    var shownBefore: Data?
    let settled = XCTNSPredicateExpectation(
      predicate: NSPredicate { _, _ in
        let shown = element.screenshot().pngRepresentation
        defer { shownBefore = shown }
        return shown == shownBefore
      }, object: nil)
    XCTAssertEqual(
      XCTWaiter.wait(for: [settled], timeout: 10), .completed, "the Keep mark does not settle",
      file: file, line: line)
  }
}
