import XCTest

// The Settings screen (spec 0002, Settings), which the Similar Photos screen
// opens: "How similar", a slider from stricter to looser that shows no
// number, and the switch that includes screenshots, each change of which
// changes the list at once, without a Scan; under Advanced, the weights and
// the switch for edited photos, each change of which changes the Suggestions
// at once; "Reset to Defaults", which asks first; and every setting, kept
// across launches, and so a reset. "How similar" on the series Fixture: a
// series of four shots, which form a Photo Group, at the Distances that the
// doc comment of `Fixture.series` gives, and a Photo with its copy. What
// ranks again, the reset, and every setting kept across launches, on the
// favorites-and-edited Fixture: its series of three shots, of which the third
// is edited, and its second Photo, with a copy edited and a copy marked a
// favorite.
final class SettingsTests: XCTestCase {
  override func setUp() {
    continueAfterFailure = false
  }

  @MainActor
  func testTheSettingsOpenFromTheListWithEverySettingAtItsDefault() {
    let app = XCUIApplication.onStandIns(fixture: "small")
    app.launch()
    XCTAssertTrue(app.noSimilarPhotosYet.waitForExistence(timeout: 10))

    openTheSettings(in: app)

    assertTheSettings(Self.defaults, in: app)
    for end in ["Stricter", "Looser"] {
      XCTAssertTrue(app.staticTexts[end].exists, "no \(end)")
    }
    // No number shows on the Settings, nor on the list above them, which
    // shows none before the first Scan. The slider reads as iOS reads one
    // without a number of its own, how far along it lies, as "40 %", and not
    // as the similarity threshold, 0.18.
    let numbers = app.staticTexts.matching(NSPredicate(format: "label MATCHES %@", ".*[0-9].*"))
    XCTAssertEqual(numbers.allElementsBoundByIndex.map(\.label), [])
    let howSimilar = app.howSimilar.value as? String ?? ""
    XCTAssertNotNil(howSimilar.range(of: "^40[^0-9]?%$", options: .regularExpression), howSimilar)
    XCTAssertTrue(app.buttons["Advanced"].exists)
    screenshot("70-the-settings-with-how-similar-without-a-number-and-screenshots-left-out")

    openAdvanced(in: app)

    assertAdvanced(Self.defaults, in: app)
    screenshot("71-advanced-with-the-weights-and-prefer-edited-photos-at-their-defaults")
    closeTheSettings(in: app)
    XCTAssertTrue(app.noSimilarPhotosYet.exists)
  }

  /// "How similar" at its stricter end, the strictest similarity threshold,
  /// 0.10, under every Distance of the series, takes the series apart and
  /// leaves the copies, which lie closer than 0.10; at its looser end, 0.30,
  /// it forms the series again. The list above the Settings changes while
  /// they show.
  @MainActor
  func testHowSimilarChangesTheListAsItMovesWithoutANewScan() {
    let app = XCUIApplication.onStandIns(fixture: "series")
    app.launch()
    app.scanUntilItIsComplete(photos: 12)
    assertTheCopiesAndTheSeries(in: app)
    screenshot("72-the-list-before-how-similar-moves")
    openTheSettings(in: app)

    pushAllTheWay(app.howSimilar, to: .bottom, in: app)

    assertHowSimilar(at: 0, in: app)
    // The list above the Settings shows the copies alone.
    XCTAssertTrue(app.photoGroups.element(boundBy: 1).waitForNonExistence(timeout: 10))
    assertPhotoGroup(app.photoGroups.firstMatch, photos: 2)
    screenshot("73-the-list-changes-as-how-similar-moves-to-stricter")
    closeTheSettings(in: app)
    XCTAssertEqual(app.photoGroups.count, 1)
    assertNoScanRanSinceTheLast(of: 12, in: app)
    screenshot("74-the-list-after-how-similar-moved-to-stricter-without-a-new-scan")

    openTheSettings(in: app)
    pushAllTheWay(app.howSimilar, to: .top, in: app)

    assertHowSimilar(at: 1, in: app)
    XCTAssertTrue(app.photoGroups.element(boundBy: 1).waitForExistence(timeout: 10))
    closeTheSettings(in: app)
    assertTheCopiesAndTheSeries(in: app)
    assertNoScanRanSinceTheLast(of: 12, in: app)
    screenshot("75-how-similar-at-looser-forms-the-series-again-without-a-new-scan")
  }

  /// The screenshots Fixture: four different Photos, a copy of the second,
  /// a screenshot of the second, and two screenshots of one screen, taken
  /// an hour after the fourth Photo.
  @MainActor
  func testIncludingScreenshotsAddsThemToTheListAtOnce() {
    let app = XCUIApplication.onStandIns(fixture: "screenshots")
    app.launch()
    app.scanUntilItIsComplete(photos: 8)
    XCTAssertTrue(app.photoGroups.firstMatch.waitForExistence(timeout: 10))
    XCTAssertEqual(app.photoGroups.count, 1)
    openTheSettings(in: app)
    let includeScreenshots = app.switches["Include screenshots"]

    toggle(includeScreenshots)

    XCTAssertEqual(includeScreenshots.value as? String, "1")
    // The list above the Settings, newest first: the second Photo with its
    // copy, saved a month later, and the screenshot of it, and the two
    // screenshots of one screen.
    XCTAssertTrue(app.photoGroups.element(boundBy: 1).waitForExistence(timeout: 10))
    screenshot("76-with-screenshots-included-they-join-the-list-at-once")
    closeTheSettings(in: app)
    XCTAssertEqual(app.photoGroups.count, 2)
    for (index, photos) in [3, 2].enumerated() {
      assertPhotoGroup(app.photoGroups.element(boundBy: index), photos: photos)
    }
    assertNoScanRanSinceTheLast(of: 8, in: app)
  }

  /// The series of the favorites-and-edited Fixture, whose third shot is
  /// edited: preferred, it ranks first and is the Keeper, though it scores
  /// lowest of the three, and once it is not, another shot is (spec 0001,
  /// user stories 46 and 47).
  @MainActor
  func testPreferEditedPhotosSwitchedOffUnderAdvancedMakesAnotherShotTheKeeperAtOnce() {
    let app = XCUIApplication.onStandIns(fixture: "favorites-and-edited")
    app.launch()
    app.scanUntilItIsComplete(photos: 13)
    openTheShots(in: app)
    assertTheShots(keepingTheEditedOne: true, in: app)
    app.backToSimilarPhotos.tap()
    openTheSettings(in: app)
    openAdvanced(in: app)
    let preferEdited = app.switches["Prefer edited photos"]

    toggle(preferEdited)

    XCTAssertEqual(preferEdited.value as? String, "0")
    closeTheSettings(in: app)
    assertNoScanRanSinceTheLast(of: 13, in: app)
    openTheShots(in: app)
    assertTheShots(keepingTheEditedOne: false, in: app)
    screenshot("77-with-edited-photos-not-preferred-another-shot-is-the-keeper-at-once")
  }

  /// The series of the favorites-and-edited Fixture, as its scores alone
  /// rank it, with edited Photos not preferred: its edited third shot
  /// scores lowest of the three under the default weights, and highest
  /// while sharpness counts for nothing, on its aesthetics (spec 0001, user
  /// stories 58 and 59).
  @MainActor
  func testAWeightMovedUnderAdvancedMakesAnotherShotTheKeeperAtOnce() {
    let app = XCUIApplication.onStandIns(fixture: "favorites-and-edited")
    app.launch()
    app.scanUntilItIsComplete(photos: 13)
    openTheSettings(in: app)
    openAdvanced(in: app)
    toggle(app.switches["Prefer edited photos"])
    closeTheSettings(in: app)
    openTheShots(in: app)
    assertTheShots(keepingTheEditedOne: false, in: app)
    app.backToSimilarPhotos.tap()
    openTheSettings(in: app)
    openAdvanced(in: app)
    let sharpness = app.sliders["Sharpness"]

    pushAllTheWay(sharpness, to: .bottom, in: app)

    assertSlider("Sharpness", shows: "0[.,]00", in: app)
    screenshot("78-the-sharpness-weight-moved-to-0-under-advanced")
    closeTheSettings(in: app)
    assertNoScanRanSinceTheLast(of: 13, in: app)
    openTheShots(in: app)
    assertTheShots(keepingTheEditedOne: true, in: app)
    screenshot("79-a-weight-moved-makes-another-shot-the-keeper-at-once")
  }

  /// Every setting moved away from its default, "How similar" to its
  /// stricter end, which takes the favorites-and-edited Fixture's series
  /// apart, its shots lying farther apart than 0.10: "Reset to Defaults"
  /// asks first; declined, it changes no setting; confirmed, it returns every
  /// one to its default at once, those under Advanced too, and the series to
  /// the list.
  @MainActor
  func testResetToDefaultsAsksFirstAndResetsEverySettingOnlyOnceConfirmed() {
    let app = XCUIApplication.onStandIns(fixture: "favorites-and-edited")
    app.launch()
    app.scanUntilItIsComplete(photos: 13)
    XCTAssertTrue(app.photoGroups.element(boundBy: 2).waitForExistence(timeout: 10))
    openTheSettings(in: app)
    moveEverySetting(howSimilarTo: .bottom, in: app)
    let moved = Self.everySettingMoved(howSimilarAt: 0)
    closeTheSettings(in: app)
    XCTAssertEqual(app.photoGroups.count, 2)
    openTheSettings(in: app)

    askToReset(in: app)

    screenshot("80-reset-to-defaults-asks-first")
    answerTheQuestionToReset("Cancel", in: app)
    assertTheSettings(moved, in: app)
    screenshot("81-a-declined-reset-changes-no-setting")
    openAdvanced(in: app)
    assertAdvanced(moved, in: app)
    backToTheSettings(in: app)
    closeTheSettings(in: app)
    XCTAssertEqual(app.photoGroups.count, 2)
    openTheSettings(in: app)

    askToReset(in: app)
    answerTheQuestionToReset("Reset", in: app)

    assertTheSettings(Self.defaults, in: app)
    screenshot("82-a-confirmed-reset-returns-every-setting-to-its-default-at-once")
    openAdvanced(in: app)
    assertAdvanced(Self.defaults, in: app)
    screenshot("83-a-confirmed-reset-returns-advanced-to-its-defaults-too")
    closeTheSettings(in: app)
    // The series is back in the list, without a Scan.
    XCTAssertTrue(app.photoGroups.element(boundBy: 2).waitForExistence(timeout: 10))
    XCTAssertEqual(app.photoGroups.count, 3)
    assertNoScanRanSinceTheLast(of: 13, in: app)
  }

  /// Every setting moved away from its default and kept across launches
  /// (spec 0001, user story 62), on the favorites-and-edited Fixture, "How
  /// similar" to its looser end: the shots of its series lie closer together
  /// than the default similarity threshold, and so than the loosest, 0.30,
  /// too. With edited Photos not preferred and sharpness counting for
  /// nothing, aesthetics alone ranks them, the edited third shot first, as
  /// `testAWeightMovedUnderAdvancedMakesAnotherShotTheKeeperAtOnce` shows,
  /// and keeps it. The other settings change no Keeper on that Fixture, and
  /// show on the Settings and Advanced alone: the switch for edited Photos
  /// ranks the second Photo's edited copy behind or ahead of the Photo it
  /// copies, which the Photo Group screen, showing its Photos newest first,
  /// does not show. A reset is kept across launches too.
  @MainActor
  func testEverySettingIsKeptAcrossLaunchesAndSoIsAReset() {
    let app = XCUIApplication.onStandIns(fixture: "favorites-and-edited")
    app.launch()
    app.scanUntilItIsComplete(photos: 13)
    openTheSettings(in: app)
    moveEverySetting(howSimilarTo: .top, in: app)
    let moved = Self.everySettingMoved(howSimilarAt: 1)
    closeTheSettings(in: app)
    openTheShots(in: app)
    assertTheShots(keepingTheEditedOne: true, in: app)
    app.terminate()

    app.launchAgainOnItsStore()

    // At launch, without a Scan, the Photo Groups are grouped and ranked with
    // the settings kept.
    let series = app.photoGroups.element(boundBy: 2)
    XCTAssertTrue(series.waitForExistence(timeout: 10))
    XCTAssertEqual(app.photoGroups.count, 3)
    assertPhotoGroup(series, photos: 3)
    app.assertNoScanRanSinceTheLaunch(of: 13)
    // The weights kept rank the edited shot first on its score.
    openTheShots(in: app)
    assertTheShots(keepingTheEditedOne: true, in: app)
    app.backToSimilarPhotos.tap()
    openTheSettings(in: app)
    assertTheSettings(moved, in: app)
    screenshot("84-after-a-new-launch-the-settings-are-kept")
    openAdvanced(in: app)
    assertAdvanced(moved, in: app)
    screenshot("85-after-a-new-launch-advanced-is-kept")
    backToTheSettings(in: app)
    askToReset(in: app)
    answerTheQuestionToReset("Reset", in: app)
    closeTheSettings(in: app)
    app.terminate()

    app.launchAgainOnItsStore()

    XCTAssertTrue(app.photoGroups.element(boundBy: 2).waitForExistence(timeout: 10))
    app.assertNoScanRanSinceTheLaunch(of: 13)
    openTheSettings(in: app)
    assertTheSettings(Self.defaults, in: app)
    screenshot("86-after-a-new-launch-the-reset-is-kept")
    openAdvanced(in: app)
    assertAdvanced(Self.defaults, in: app)
    screenshot("87-after-a-new-launch-advanced-is-reset-too")
  }

  /// An end of a slider's range: its bottom, at its left, or its top, at its
  /// right.
  private enum End {
    case bottom, top
  }

  /// The settings as the Settings and Advanced show them.
  private struct Shown {
    /// Where the thumb of "How similar" lies, from 0 at its stricter end to
    /// 1 at its looser end.
    var howSimilar: CGFloat
    /// The value of the switch "Include screenshots": "0" off, "1" on.
    var includeScreenshots: String
    /// Each weight's name, and the value its slider shows, a regular
    /// expression.
    var weights: [(name: String, shows: String)]
    /// The value of the switch "Prefer edited photos".
    var preferEditedPhotos: String
  }

  /// Every setting at its default (spec 0002, Settings): "How similar" at a
  /// similarity threshold of 0.18, two fifths of the way from stricter, at
  /// 0.10, to looser, at 0.30; screenshots left out; the weights of face
  /// quality 0.35, sharpness 0.25, aesthetics 0.25 and pixel count 0.15; and
  /// edited Photos preferred.
  private static let defaults = Shown(
    howSimilar: 0.4, includeScreenshots: "0",
    weights: [
      ("Face quality", "0[.,]35"), ("Sharpness", "0[.,]25"), ("Aesthetics", "0[.,]25"),
      ("Pixel count", "0[.,]15"),
    ],
    preferEditedPhotos: "1")

  /// Every setting as `moveEverySetting(howSimilarTo:in:)` moves it, each to
  /// an end of its range away from its default, with "How similar" where
  /// given: screenshots included; sharpness at its bottom of 0, and
  /// aesthetics at its top of 1, which rank the favorites-and-edited
  /// Fixture's edited shot first while edited Photos are not preferred; face
  /// quality, which no generated Photo has, and the pixel count, equal on
  /// each shot, at their top; and edited Photos not preferred.
  private static func everySettingMoved(howSimilarAt howSimilar: CGFloat) -> Shown {
    Shown(
      howSimilar: howSimilar, includeScreenshots: "1",
      weights: [
        ("Face quality", "1[.,]00"), ("Sharpness", "0[.,]00"), ("Aesthetics", "1[.,]00"),
        ("Pixel count", "1[.,]00"),
      ],
      preferEditedPhotos: "0")
  }

  /// Moves every setting, on the Settings and under Advanced, as
  /// `everySettingMoved(howSimilarAt:)` says, "How similar" to the end given,
  /// and returns to the Settings.
  @MainActor
  private func moveEverySetting(
    howSimilarTo end: End, in app: XCUIApplication, file: StaticString = #filePath,
    line: UInt = #line
  ) {
    pushAllTheWay(app.howSimilar, to: end, in: app, file: file, line: line)
    toggle(app.switches["Include screenshots"])
    openAdvanced(in: app, file: file, line: line)
    for (name, end) in [
      ("Face quality", End.top), ("Sharpness", .bottom), ("Aesthetics", .top),
      ("Pixel count", .top),
    ] {
      pushAllTheWay(app.sliders[name], to: end, in: app, file: file, line: line)
    }
    toggle(app.switches["Prefer edited photos"])
    backToTheSettings(in: app, file: file, line: line)
  }

  /// Asserts what the Settings show: "How similar" where given, whole on the
  /// screen, and the switch "Include screenshots".
  @MainActor
  private func assertTheSettings(
    _ shown: Shown, in app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line
  ) {
    assertHowSimilar(at: shown.howSimilar, in: app, file: file, line: line)
    let includeScreenshots = app.switches["Include screenshots"]
    XCTAssertEqual(
      includeScreenshots.value as? String, shown.includeScreenshots, "Include screenshots",
      file: file, line: line)
    assertWholeOnTheScreen(
      [app.staticTexts["How similar"], app.howSimilar, includeScreenshots], below: app.settingsBar,
      in: app, file: file, line: line)
  }

  /// Asserts what Advanced shows: each weight's slider with its value, and
  /// the switch "Prefer edited photos", all whole on the screen.
  @MainActor
  private func assertAdvanced(
    _ shown: Shown, in app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line
  ) {
    for (name, value) in shown.weights {
      assertSlider(name, shows: value, in: app, file: file, line: line)
    }
    let preferEdited = app.switches["Prefer edited photos"]
    XCTAssertEqual(
      preferEdited.value as? String, shown.preferEditedPhotos, "Prefer edited photos",
      file: file, line: line)
    assertWholeOnTheScreen(
      shown.weights.flatMap { [app.staticTexts[$0.name], app.sliders[$0.name]] } + [preferEdited],
      below: app.advancedBar, in: app, file: file, line: line)
  }

  /// Asserts that the thumb of "How similar" lies where given, from 0 at its
  /// stricter end to 1 at its looser end.
  @MainActor
  private func assertHowSimilar(
    at position: CGFloat, in app: XCUIApplication, file: StaticString = #filePath,
    line: UInt = #line
  ) {
    XCTAssertTrue(app.howSimilar.exists, "no slider How similar", file: file, line: line)
    XCTAssertEqual(
      app.howSimilar.normalizedSliderPosition, position, accuracy: 0.01, "How similar", file: file,
      line: line)
  }

  /// Taps Advanced on the Settings, pulled up to the whole screen, and waits
  /// until Advanced shows.
  @MainActor
  private func openAdvanced(
    in app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line
  ) {
    pullUpTheSettings(in: app, file: file, line: line)
    let advanced = app.buttons["Advanced"]
    app.scrollDown(to: advanced, file: file, line: line)
    advanced.tap()
    XCTAssertTrue(app.advancedBar.waitForExistence(timeout: 10), file: file, line: line)
  }

  /// Goes back from Advanced to the Settings.
  @MainActor
  private func backToTheSettings(
    in app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line
  ) {
    app.advancedBar.buttons["Settings"].tap()
    XCTAssertTrue(app.settingsBar.waitForExistence(timeout: 10), file: file, line: line)
  }

  /// Taps "Reset to Defaults" at the end of the Settings, pulled up to the
  /// whole screen, and waits until the question whether to reset shows.
  @MainActor
  private func askToReset(
    in app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line
  ) {
    pullUpTheSettings(in: app, file: file, line: line)
    let reset = app.buttons["Reset to Defaults"]
    app.scrollDown(to: reset, file: file, line: line)
    reset.tap()
    XCTAssertTrue(
      app.questionToReset.waitForExistence(timeout: 10), "no question", file: file, line: line)
  }

  /// Answers the question whether to reset with the button named, and waits
  /// until it is gone.
  @MainActor
  private func answerTheQuestionToReset(
    _ answer: String, in app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line
  ) {
    app.questionToReset.buttons[answer].tap()
    XCTAssertTrue(
      app.questionToReset.waitForNonExistence(timeout: 10), file: file, line: line)
  }

  /// Drags the slider's thumb past the end of its range given, as the User
  /// pushes a slider all the way, so that it stops at that end:
  /// `adjust(toNormalizedSliderPosition:)` to an end stopped a step short of
  /// it now and then, as at 0.05 of a weight, or did not move the slider at
  /// all, as the pixel count's from its default of 0.15 to 0. The slider is
  /// to show another value at that end than it shows now. A drag on a slider
  /// of the Settings now and then moves the Settings in place of the thumb,
  /// as `adjustUntilItsValueChanges(toNormalizedSliderPosition:)` says, so it
  /// pushes again where the value stayed, and fails after three pushes. It
  /// presses the thumb at its middle, which lies half the thumb's width in
  /// from the slider's edge at either end: pressed at the slider's edge, the
  /// thumb at an end did not move.
  @MainActor
  private func pushAllTheWay(
    _ slider: XCUIElement, to end: End, in app: XCUIApplication, file: StaticString = #filePath,
    line: UInt = #line
  ) {
    // Half the width of a slider's thumb on iOS 26, in points.
    let thumbInset: CGFloat = 18
    let unmoved = slider.value as? String
    for _ in 0..<3 {
      let frame = slider.frame
      let thumb = slider.coordinate(withNormalizedOffset: CGVector(dx: 0, dy: 0.5)).withOffset(
        CGVector(
          dx: thumbInset + slider.normalizedSliderPosition * (frame.width - 2 * thumbInset), dy: 0
        ))
      let past =
        switch end {
        case .bottom: app.point(x: frame.minX - 16, y: frame.midY)
        case .top: app.point(x: frame.maxX + 16, y: frame.midY)
        }

      thumb.press(
        forDuration: 0.2, thenDragTo: past, withVelocity: .slow, thenHoldForDuration: 0.1)
      if slider.value as? String != unmoved { return }
    }
    XCTFail(
      "\(slider.label) kept its value \(unmoved ?? "nil") after three pushes", file: file,
      line: line)
  }

  /// Asserts that the screen shows each element given whole, below the bar
  /// given, of the Settings or of Advanced, and within the screen, so that
  /// the screenshot shows it.
  @MainActor
  private func assertWholeOnTheScreen(
    _ elements: [XCUIElement], below bar: XCUIElement, in app: XCUIApplication,
    file: StaticString = #filePath, line: UInt = #line
  ) {
    let screen = CGRect(
      x: app.frame.minX, y: bar.frame.maxY, width: app.frame.width,
      height: app.frame.maxY - bar.frame.maxY)
    for element in elements {
      XCTAssertTrue(element.isHittable, "\(element) is not on the screen", file: file, line: line)
      XCTAssertTrue(
        screen.contains(element.frame), "\(element) at \(element.frame) is cut off at \(screen)",
        file: file, line: line)
    }
  }

  /// Asserts that the list shows the series Fixture's two Photo Groups,
  /// newest first: its first Photo and the copy of it, saved a month later,
  /// and its series of four shots.
  @MainActor
  private func assertTheCopiesAndTheSeries(
    in app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line
  ) {
    XCTAssertTrue(
      app.photoGroups.element(boundBy: 1).waitForExistence(timeout: 10), file: file, line: line)
    XCTAssertEqual(app.photoGroups.count, 2, file: file, line: line)
    assertPhotoGroup(app.photoGroups.element(boundBy: 0), photos: 2, file: file, line: line)
    assertPhotoGroup(app.photoGroups.element(boundBy: 1), photos: 4, file: file, line: line)
  }

  /// Asserts that the Photo Groups screen shows the count of the last Scan,
  /// of that many Photos, each analyzed, and no Scan running: none ran since.
  @MainActor
  private func assertNoScanRanSinceTheLast(
    of photos: Int, in app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line
  ) {
    XCTAssertTrue(app.photosChecked("\(photos)", of: photos).exists, file: file, line: line)
    XCTAssertFalse(app.lookingThroughThePhotos.exists, file: file, line: line)
  }

  /// Taps the oldest Photo Group of the favorites-and-edited Fixture, the
  /// third, its series of three shots, and waits until the Photo Group
  /// screen shows all three.
  @MainActor
  private func openTheShots(
    in app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line
  ) {
    let photoGroup = app.photoGroups.element(boundBy: 2)
    XCTAssertTrue(photoGroup.waitForExistence(timeout: 10), file: file, line: line)
    photoGroup.tap()
    app.assertThePhotoGroupScreenShows(photos: 3, file: file, line: line)
  }

  /// Asserts that the Photo Group screen shows the three shots of the
  /// favorites-and-edited Fixture's series newest first, the edited third
  /// first, and keeps the one its Suggestion ranks first alone, as the
  /// Suggestion of a Photo Group without a favorite does: the edited shot
  /// where `keepsTheEditedOne`, and another shot otherwise.
  @MainActor
  private func assertTheShots(
    keepingTheEditedOne keepsTheEditedOne: Bool, in app: XCUIApplication,
    file: StaticString = #filePath, line: UInt = #line
  ) {
    assertGridPhoto(
      app.gridPhotos.element(boundBy: 0), isKeeper: keepsTheEditedOne, status: ["Edited"],
      file: file, line: line)
    for index in 1..<3 {
      let shot = app.gridPhotos.element(boundBy: index)
      assertThumbnails(1, in: shot, file: file, line: line)
      XCTAssertFalse(shot.staticTexts["Edited"].exists, file: file, line: line)
    }
    XCTAssertEqual(app.grid.keeperBadges.count, 1, "Keepers", file: file, line: line)
  }

  /// Asserts that the slider named shows a value, the whole of which the
  /// regular expression given matches, and its name.
  @MainActor
  private func assertSlider(
    _ name: String, shows value: String, in app: XCUIApplication, file: StaticString = #filePath,
    line: UInt = #line
  ) {
    let slider = app.sliders[name]
    XCTAssertTrue(slider.exists, "no slider \(name)", file: file, line: line)
    let shown = slider.value as? String ?? ""
    XCTAssertNotNil(
      shown.range(of: "^\(value)$", options: .regularExpression), "\(name) shows \(shown)",
      file: file, line: line)
    XCTAssertTrue(app.staticTexts[name].exists, "no name \(name)", file: file, line: line)
  }

  /// Flips the switch, as the User does with a tap on it, and not on its
  /// label, which a tap on the middle of its row would hit.
  @MainActor
  private func toggle(_ toggle: XCUIElement) {
    toggle.coordinate(withNormalizedOffset: CGVector(dx: 0.95, dy: 0.5)).tap()
  }
}

extension XCUIApplication {
  /// The question that "Reset to Defaults" asks before it resets.
  @MainActor
  fileprivate var questionToReset: XCUIElement {
    alerts["Reset to Defaults?"]
  }
}
