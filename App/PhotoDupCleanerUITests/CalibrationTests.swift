import XCTest

// The Calibration panel (spec 0001, Settings and The screens), which the
// Photo Groups screen opens until the Settings screen of spec 0002 takes its
// place: its sliders, each showing its value, and its switches, each change
// of which groups and ranks again at once, without a Scan; and its settings,
// kept across launches. Its one threshold, the similarity threshold (spec
// 0002, Settings), on the series Fixture: a series of four shots, which form
// a Photo Group, at the Distances that the doc comment of `Fixture.series`
// gives, and a Photo with its copy. What ranks again, and every setting kept
// across launches, on the favorites-and-edited Fixture: its series of three
// shots, of which the third is edited, and its second Photo, with a copy
// edited and a copy marked a favorite.
final class CalibrationTests: XCTestCase {
  override func setUp() {
    continueAfterFailure = false
  }

  @MainActor
  func testThePanelOpensFromThePhotoGroupsScreenWithEverySettingAtItsDefault() {
    let app = XCUIApplication.onStandIns(fixture: "small")
    app.launch()
    XCTAssertTrue(app.noSimilarPhotosYet.waitForExistence(timeout: 10))

    openTheCalibrationPanel(in: app)

    assertSlider("Similarity threshold", shows: "0[.,]18", in: app)
    // One threshold, and no time window: those of spec 0001 are gone.
    for gone in ["Duplicate threshold", "Similar threshold", "Time window"] {
      XCTAssertFalse(app.sliders[gone].exists, gone)
      XCTAssertFalse(app.staticTexts[gone].exists, gone)
    }
    screenshot("70-the-calibration-panel-opens-with-one-similarity-threshold")

    pullUpThePanel(in: app)
    for (weight, value) in [
      ("Face quality", "0[.,]35"), ("Sharpness", "0[.,]25"), ("Aesthetics", "0[.,]25"),
      ("Pixel count", "0[.,]15"),
    ] {
      app.scrollDown(to: app.sliders[weight])
      assertSlider(weight, shows: value, in: app)
    }
    let preferEdited = app.switches["Prefer edited photos"]
    let groupScreenshots = app.switches["Group screenshots"]
    app.scrollDown(to: groupScreenshots)
    XCTAssertEqual(preferEdited.value as? String, "1")
    XCTAssertEqual(groupScreenshots.value as? String, "0")
    screenshot("71-the-weights-and-the-switches-at-their-defaults")

    closeTheCalibrationPanel(in: app)

    XCTAssertTrue(app.noSimilarPhotosYet.exists)
  }

  /// The similarity threshold at the strictest end of its range, 0.10,
  /// under every Distance of the series, takes the series apart and leaves
  /// the copies, which lie closer than 0.10; at the loosest, 0.30, it forms
  /// the series again.
  @MainActor
  func testTheSimilarityThresholdTakesASeriesApartAndFormsItAgainAtOnceWithoutAScan() {
    let app = XCUIApplication.onStandIns(fixture: "series")
    app.launch()
    app.scanUntilItIsComplete(photos: 12)
    XCTAssertTrue(app.photoGroups.element(boundBy: 1).waitForExistence(timeout: 10))
    openTheCalibrationPanel(in: app)

    pushAllTheWay(app.similarityThreshold, to: .bottom, in: app)

    assertSlider("Similarity threshold", shows: "0[.,]10", in: app)
    // The Photo Groups screen above the panel shows the copies alone.
    XCTAssertTrue(app.photoGroups.element(boundBy: 1).waitForNonExistence(timeout: 10))
    assertPhotoGroup(app.photoGroups.firstMatch, photos: 2)
    screenshot("76-the-strictest-similarity-threshold-takes-a-series-apart-at-once")

    pushAllTheWay(app.similarityThreshold, to: .top, in: app)

    assertSlider("Similarity threshold", shows: "0[.,]30", in: app)
    XCTAssertTrue(app.photoGroups.element(boundBy: 1).waitForExistence(timeout: 10))
    closeTheCalibrationPanel(in: app)
    XCTAssertEqual(app.photoGroups.count, 2)
    assertPhotoGroup(app.photoGroups.element(boundBy: 0), photos: 2)
    assertPhotoGroup(app.photoGroups.element(boundBy: 1), photos: 4)
    assertNoScanRanSinceTheLast(of: 12, in: app)
    screenshot("77-the-loosest-similarity-threshold-forms-the-series-again-without-a-new-scan")
  }

  /// The screenshots Fixture: four different Photos, a copy of the second,
  /// a screenshot of the second, and two screenshots of one screen, taken
  /// an hour after the fourth Photo.
  @MainActor
  func testSwitchingScreenshotsOnGroupsThemAtOnce() {
    let app = XCUIApplication.onStandIns(fixture: "screenshots")
    app.launch()
    app.scanUntilItIsComplete(photos: 8)
    XCTAssertTrue(app.photoGroups.firstMatch.waitForExistence(timeout: 10))
    XCTAssertEqual(app.photoGroups.count, 1)
    openTheCalibrationPanel(in: app)
    pullUpThePanel(in: app)
    let groupScreenshots = app.switches["Group screenshots"]
    app.scrollDown(to: groupScreenshots)

    toggle(groupScreenshots)

    XCTAssertEqual(groupScreenshots.value as? String, "1")
    closeTheCalibrationPanel(in: app)
    // Newest first: the second Photo with its copy, saved a month later, and
    // the screenshot of it, and the two screenshots of one screen.
    XCTAssertTrue(app.photoGroups.element(boundBy: 1).waitForExistence(timeout: 10))
    XCTAssertEqual(app.photoGroups.count, 2)
    for (index, photos) in [3, 2].enumerated() {
      assertPhotoGroup(app.photoGroups.element(boundBy: index), photos: photos)
    }
    assertNoScanRanSinceTheLast(of: 8, in: app)
    screenshot("78-with-screenshots-grouped-they-join-the-photo-groups-at-once")
  }

  /// The series of the favorites-and-edited Fixture, whose third shot is
  /// edited: preferred, it ranks first and is the Keeper, though it scores
  /// lowest of the three, and once it is not, another shot is (spec 0001,
  /// user stories 46 and 47).
  @MainActor
  func testSwitchingEditedPhotosOffRanksTheEditedShotByItsScoreAtOnce() {
    let app = XCUIApplication.onStandIns(fixture: "favorites-and-edited")
    app.launch()
    app.scanUntilItIsComplete(photos: 13)
    openTheShots(in: app)
    assertTheShots(keepingTheEditedOne: true, in: app)
    app.backToSimilarPhotos.tap()
    openTheCalibrationPanel(in: app)
    pullUpThePanel(in: app)
    let preferEdited = app.switches["Prefer edited photos"]
    app.scrollDown(to: preferEdited)

    toggle(preferEdited)

    XCTAssertEqual(preferEdited.value as? String, "0")
    closeTheCalibrationPanel(in: app)
    assertNoScanRanSinceTheLast(of: 13, in: app)
    openTheShots(in: app)
    assertTheShots(keepingTheEditedOne: false, in: app)
    screenshot("81-with-edited-photos-not-preferred-another-shot-is-the-keeper-at-once")
  }

  /// The series of the favorites-and-edited Fixture, as its scores alone
  /// rank it, with edited Photos not preferred: its edited third shot
  /// scores lowest of the three under the default weights, and highest
  /// while sharpness counts for nothing, on its aesthetics (spec 0001, user
  /// stories 58 and 59).
  @MainActor
  func testAWeightMovedRanksAgainAtOnce() {
    let app = XCUIApplication.onStandIns(fixture: "favorites-and-edited")
    app.launch()
    app.scanUntilItIsComplete(photos: 13)
    openTheCalibrationPanel(in: app)
    pullUpThePanel(in: app)
    let preferEdited = app.switches["Prefer edited photos"]
    app.scrollDown(to: preferEdited)
    toggle(preferEdited)
    closeTheCalibrationPanel(in: app)
    openTheShots(in: app)
    assertTheShots(keepingTheEditedOne: false, in: app)
    app.backToSimilarPhotos.tap()
    openTheCalibrationPanel(in: app)
    pullUpThePanel(in: app)
    let sharpness = app.sliders["Sharpness"]
    app.scrollDown(to: sharpness)

    pushAllTheWay(sharpness, to: .bottom, in: app)

    assertSlider("Sharpness", shows: "0[.,]00", in: app)
    screenshot("82-the-sharpness-weight-moved-to-0")
    closeTheCalibrationPanel(in: app)
    assertNoScanRanSinceTheLast(of: 13, in: app)
    openTheShots(in: app)
    assertTheShots(keepingTheEditedOne: true, in: app)
    screenshot("83-a-weight-moved-makes-another-photo-the-keeper-at-once")
  }

  /// Every setting moved on the panel to an end of its range away from its
  /// default, and kept across launches (spec 0001, user story 62), on the
  /// favorites-and-edited Fixture. The shots of its series lie closer together
  /// than the default similarity threshold, and so than the loosest, 0.30,
  /// too. With edited Photos not preferred and sharpness counting for
  /// nothing, aesthetics alone ranks them, the edited third shot first, as
  /// `testAWeightMovedRanksAgainAtOnce` shows, and keeps it. The other
  /// settings change no Keeper on that Fixture, and show on the panel alone:
  /// the switch for edited Photos ranks the second Photo's edited copy behind
  /// or ahead of the Photo it copies, which the Photo Group screen, showing
  /// its Photos newest first, does not show.
  @MainActor
  func testEverySettingIsKeptAcrossLaunches() {
    let app = XCUIApplication.onStandIns(fixture: "favorites-and-edited")
    app.launch()
    app.scanUntilItIsComplete(photos: 13)
    openTheCalibrationPanel(in: app)
    for (name, end, _) in Self.groupingMoved {
      pushAllTheWay(app.sliders[name], to: end, in: app)
    }
    assertShownWholeWithTheirValues(sliders: Self.groupingMoved, in: app)
    pullUpThePanel(in: app)
    showTheWeightsAndTheSwitches(in: app)
    for (name, end, _) in Self.weightsMoved {
      pushAllTheWay(app.sliders[name], to: end, in: app)
    }
    for (name, _) in Self.switchesFlipped {
      toggle(app.switches[name])
    }
    assertShownWholeWithTheirValues(sliders: Self.weightsMoved, in: app)
    assertShownWholeWithTheirValues(switches: Self.switchesFlipped, in: app)
    closeTheCalibrationPanel(in: app)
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
    screenshot("84-at-launch-the-photo-groups-are-grouped-with-the-settings-kept-without-a-scan")
    // The weights kept rank the edited shot first on its score.
    openTheShots(in: app)
    assertTheShots(keepingTheEditedOne: true, in: app)
    screenshot("85-at-launch-the-weights-kept-rank-the-edited-shot-first")
    app.backToSimilarPhotos.tap()

    openTheCalibrationPanel(in: app)

    assertShownWholeWithTheirValues(sliders: Self.groupingMoved, in: app)
    screenshot("87-at-launch-the-panel-shows-the-similarity-threshold-kept")
    pullUpThePanel(in: app)
    showTheWeightsAndTheSwitches(in: app)
    assertShownWholeWithTheirValues(sliders: Self.weightsMoved, in: app)
    assertShownWholeWithTheirValues(switches: Self.switchesFlipped, in: app)
    screenshot("88-at-launch-the-panel-shows-the-weights-and-the-switches-kept")
  }

  /// An end of a slider's range: its bottom, at its left, or its top, at its
  /// right.
  private enum End {
    case bottom, top
  }

  /// A slider of the panel, the end of its range a test pushes it to, and
  /// the value it shows there, a regular expression.
  private typealias MovedSlider = (name: String, end: End, shown: String)

  /// A switch of the panel, and the value it shows once flipped from its
  /// default: "0" off, and "1" on.
  private typealias FlippedSwitch = (name: String, shown: String)

  /// The slider of the panel's first section, as
  /// `testEverySettingIsKeptAcrossLaunches` moves it, to an end of its range
  /// away from its default: the similarity threshold to its loosest.
  private static let groupingMoved: [MovedSlider] = [("Similarity threshold", .top, "0[.,]30")]

  /// The weights, as `groupingMoved` the sliders above them: sharpness to
  /// its bottom of 0 and aesthetics to its top of 1, which rank the
  /// favorites-and-edited Fixture's edited shot first while edited Photos
  /// are not preferred; and face quality, which no generated Photo has, and
  /// the pixel count, equal on each shot, to their top.
  private static let weightsMoved: [MovedSlider] = [
    ("Face quality", .top, "1[.,]00"), ("Sharpness", .bottom, "0[.,]00"),
    ("Aesthetics", .top, "1[.,]00"), ("Pixel count", .top, "1[.,]00"),
  ]

  /// The switches, each as `testEverySettingIsKeptAcrossLaunches` flips it.
  private static let switchesFlipped: [FlippedSwitch] = [
    ("Prefer edited photos", "0"), ("Group screenshots", "1"),
  ]

  /// Drags the slider's thumb past the end of its range given, as the User
  /// pushes a slider all the way, so that it stops at that end:
  /// `adjust(toNormalizedSliderPosition:)` to an end stopped a step short of
  /// it now and then, as at 0.05 of a weight, or did not move the slider at
  /// all, as the pixel count's from its default of 0.15 to 0. The slider is
  /// to show another value at that end than it shows now. A drag on a slider
  /// of the panel now and then moves the panel in place of the thumb, as
  /// `adjustUntilItsValueChanges(toNormalizedSliderPosition:)` says, so it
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

  /// Asserts that each slider given shows its value, and that the panel shows
  /// it whole: its name, beside which the panel shows its value, and the
  /// slider below them. The panel holds only the rows it shows, so that it
  /// has none of a section scrolled away.
  @MainActor
  private func assertShownWholeWithTheirValues(
    sliders: [MovedSlider], in app: XCUIApplication, file: StaticString = #filePath,
    line: UInt = #line
  ) {
    for (name, _, shown) in sliders {
      assertSlider(name, shows: shown, in: app, file: file, line: line)
      assertWholeOnThePanel(
        [app.staticTexts[name], app.sliders[name]], in: app, file: file, line: line)
    }
  }

  /// Asserts that each switch given shows its value, and that the panel
  /// shows it whole: its row, which holds its name and its value.
  @MainActor
  private func assertShownWholeWithTheirValues(
    switches: [FlippedSwitch], in app: XCUIApplication, file: StaticString = #filePath,
    line: UInt = #line
  ) {
    for (name, shown) in switches {
      XCTAssertEqual(app.switches[name].value as? String, shown, name, file: file, line: line)
      assertWholeOnThePanel([app.switches[name]], in: app, file: file, line: line)
    }
  }

  /// Scrolls the panel, pulled up, until the header of its weights lies just
  /// below its bar, where the four weights and the two switches below them
  /// show together, as the User drags the panel's content up and holds it
  /// before letting go. That they show whole is for the caller to assert.
  @MainActor
  private func showTheWeightsAndTheSwitches(
    in app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line
  ) {
    // A section's header may show in capitals.
    let header = app.staticTexts.matching(NSPredicate(format: "label ==[c] %@", "Weights"))
      .firstMatch
    app.scrollDown(to: header, file: file, line: line)
    let bar = app.calibrationPanelBar.frame

    header.dragAndHold(to: app.point(x: header.frame.midX, y: bar.maxY + header.frame.height))
  }

  /// Asserts that the panel shows each element given whole, below its bar
  /// and within the screen.
  @MainActor
  private func assertWholeOnThePanel(
    _ elements: [XCUIElement], in app: XCUIApplication, file: StaticString = #filePath,
    line: UInt = #line
  ) {
    let bar = app.calibrationPanelBar.frame
    let panel = CGRect(
      x: app.frame.minX, y: bar.maxY, width: app.frame.width, height: app.frame.maxY - bar.maxY)
    for element in elements {
      XCTAssertTrue(element.isHittable, "\(element) is not on the screen", file: file, line: line)
      XCTAssertTrue(
        panel.contains(element.frame), "\(element) at \(element.frame) is cut off at \(panel)",
        file: file, line: line)
    }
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
  /// regular expression given matches.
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
