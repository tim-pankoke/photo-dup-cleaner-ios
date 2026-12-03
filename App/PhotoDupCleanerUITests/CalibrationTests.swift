import XCTest

// The Calibration panel (spec 0001, Settings and The screens), which the
// Photo Groups screen opens: its sliders, each showing its value, and its
// switches, each change of which groups and ranks again at once, without a
// Scan; and its settings, kept across launches. The thresholds on the series
// Fixture: a series of four shots, which form a Similar Photo Group, at the
// Distances that the doc comment of `Fixture.series` gives, and a Photo with
// its copy. What ranks again, and every setting kept across launches, on the
// favorites-and-edited Fixture: its series of three shots, of which the third
// is edited, and its second Photo, with a copy edited and a copy marked a
// favorite.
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

    assertSlider("Duplicate threshold", shows: "0[.,]100", in: app)
    assertSlider("Similar threshold", shows: "0[.,]500", in: app)
    assertSlider("Time window", shows: "2 minutes", in: app)
    screenshot("70-the-calibration-panel-opens-from-the-photo-groups-screen")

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

  @MainActor
  func testTheDuplicateThresholdMovedPastTheSimilarThresholdMovesItToo() throws {
    let app = XCUIApplication.onStandIns(fixture: "small")
    app.launch()
    openTheCalibrationPanel(in: app)
    let duplicate = app.sliders["Duplicate threshold"]
    let similar = app.sliders["Similar threshold"]

    similar.adjustUntilItsValueChanges(toNormalizedSliderPosition: 0.3)
    let similarBefore = try number(shownBy: similar)
    XCTAssertLessThan(similarBefore, 0.4)
    duplicate.adjustUntilItsValueChanges(toNormalizedSliderPosition: 1)

    // The Duplicate threshold near its top of 0.5 raised the Similar one to
    // it.
    let raised = try number(shownBy: duplicate)
    XCTAssertGreaterThan(raised, similarBefore)
    XCTAssertEqual(try number(shownBy: similar), raised)
    screenshot("73-the-duplicate-threshold-raised-past-the-similar-raises-it-too")

    similar.adjustUntilItsValueChanges(toNormalizedSliderPosition: 0.2)

    let lowered = try number(shownBy: similar)
    XCTAssertLessThan(lowered, 0.5)
    XCTAssertEqual(try number(shownBy: duplicate), lowered)
    screenshot("74-the-similar-threshold-lowered-past-the-duplicate-lowers-it-too")
  }

  /// The Similar threshold lowered under every Distance of the series takes
  /// the series apart and leaves the copies, and raised, it forms the series
  /// again.
  @MainActor
  func testTheSimilarThresholdTakesASeriesApartAndFormsItAgainAtOnceWithoutAScan() throws {
    let app = XCUIApplication.onStandIns(fixture: "series")
    app.launch()
    app.scanUntilItIsComplete(photos: 12)
    XCTAssertTrue(app.photoGroups.element(boundBy: 1).waitForExistence(timeout: 10))
    openTheCalibrationPanel(in: app)
    let similar = app.sliders["Similar threshold"]

    similar.adjustUntilItsValueChanges(toNormalizedSliderPosition: 0.15)

    let lowered = try number(shownBy: similar)
    XCTAssertGreaterThan(lowered, 0)
    // Under every Distance of the series (`Fixture.series`).
    XCTAssertLessThan(lowered, 0.17)
    // The Photo Groups screen above the panel shows the copies alone.
    XCTAssertTrue(app.photoGroups.element(boundBy: 1).waitForNonExistence(timeout: 10))
    assertPhotoGroup(app.photoGroups.firstMatch, tier: "Duplicate", photos: 2)
    screenshot("76-a-tighter-similar-threshold-takes-a-series-apart-at-once")

    pushAllTheWay(similar, to: .top, in: app)

    XCTAssertTrue(app.photoGroups.element(boundBy: 1).waitForExistence(timeout: 10))
    closeTheCalibrationPanel(in: app)
    XCTAssertEqual(app.photoGroups.count, 2)
    assertPhotoGroup(app.photoGroups.element(boundBy: 0), tier: "Similar", photos: 4)
    assertPhotoGroup(app.photoGroups.element(boundBy: 1), tier: "Duplicate", photos: 2)
    assertNoScanRanSinceTheLast(of: 12, in: app)
    screenshot("77-a-looser-similar-threshold-forms-the-series-again-without-a-new-scan")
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
    // Newest first: the two screenshots of one screen, and the second Photo
    // with its copy and the screenshot of it.
    XCTAssertTrue(app.photoGroups.element(boundBy: 1).waitForExistence(timeout: 10))
    XCTAssertEqual(app.photoGroups.count, 2)
    for (index, photos) in [2, 3].enumerated() {
      assertPhotoGroup(app.photoGroups.element(boundBy: index), tier: "Duplicate", photos: photos)
    }
    assertNoScanRanSinceTheLast(of: 8, in: app)
    screenshot("78-with-screenshots-grouped-they-join-the-photo-groups-at-once")
  }

  /// The series of the favorites-and-edited Fixture, whose third shot is
  /// edited: preferred, it ranks first, though it scores lowest of the
  /// three, and last once it is not (spec 0001, user stories 46 and 47).
  @MainActor
  func testSwitchingEditedPhotosOffRanksTheEditedShotByItsScoreAtOnce() {
    let app = XCUIApplication.onStandIns(fixture: "favorites-and-edited")
    app.launch()
    app.scanUntilItIsComplete(photos: 13)
    openTheShots(in: app)
    assertTheShots(rankingTheEditedOneAt: 1, in: app)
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
    assertTheShots(rankingTheEditedOneAt: 3, in: app)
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
    assertTheShots(rankingTheEditedOneAt: 3, in: app)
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
    assertTheShots(rankingTheEditedOneAt: 1, in: app)
    screenshot("83-a-weight-moved-makes-another-photo-the-keeper-at-once")
  }

  /// Every setting moved on the panel to an end of its range away from its
  /// default, and kept across launches (spec 0001, user story 62), on the
  /// favorites-and-edited Fixture. The shots of its series lie closer together
  /// than 0.5: with the Duplicate threshold at that, its top, they form a
  /// Duplicate Photo Group. With edited Photos not preferred and sharpness
  /// counting for nothing, aesthetics alone ranks them, the edited third
  /// shot first, as `testAWeightMovedRanksAgainAtOnce` shows; preferred, the
  /// edited shot would rank first all the same. So the switch shows on the
  /// Fixture's second Photo and its edited copy, which score the same: with
  /// edited Photos not preferred, the copy, saved a week later, ranks behind
  /// the Photo it copies, and preferred, ahead of it. The other settings
  /// change nothing on that Fixture, and show on the panel alone.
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
    openTheShots(of: "Duplicate", in: app)
    assertTheShots(rankingTheEditedOneAt: 1, in: app)
    app.terminate()

    app.launchAgainOnItsStore()

    // At launch, without a Scan, the Photo Groups are grouped and ranked with
    // the settings kept: the series as a Duplicate.
    let series = app.photoGroups.firstMatch
    XCTAssertTrue(series.waitForExistence(timeout: 10))
    XCTAssertEqual(app.photoGroups.count, 3)
    assertPhotoGroup(series, tier: "Duplicate", photos: 3)
    app.assertNoScanRanSinceTheLaunch(of: 13)
    screenshot("84-at-launch-the-photo-groups-are-grouped-with-the-settings-kept-without-a-scan")
    // The weights kept rank the edited shot first on its score.
    openTheShots(of: "Duplicate", in: app)
    assertTheShots(rankingTheEditedOneAt: 1, in: app)
    screenshot("85-at-launch-the-weights-kept-rank-the-edited-shot-first")
    app.backToSimilarPhotos.tap()
    // The switch kept ranks the edited copy behind the Photo it copies.
    openTheCopiesOfTheSecondPhoto(in: app)
    let statuses: [Set<String>] = [["Favorite"], [], ["Edited"]]
    for (index, status) in statuses.enumerated() {
      assertGridPhoto(
        app.gridPhotos.element(boundBy: index), isKeeper: index == 0, status: status)
    }
    screenshot("86-at-launch-the-switch-kept-ranks-the-edited-copy-behind-the-photo-it-copies")
    app.backToSimilarPhotos.tap()

    openTheCalibrationPanel(in: app)

    assertShownWholeWithTheirValues(sliders: Self.groupingMoved, in: app)
    screenshot("87-at-launch-the-panel-shows-the-thresholds-and-the-time-window-kept")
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

  /// The sliders of the panel's first section, each as
  /// `testEverySettingIsKeptAcrossLaunches` moves it, to an end of its range
  /// away from its default: the Duplicate threshold to its top, which
  /// leaves the Similar threshold of 0.5 as it is, the Similar threshold to
  /// its top above it, and the time window to its bottom.
  private static let groupingMoved: [MovedSlider] = [
    ("Duplicate threshold", .top, "0[.,]500"), ("Similar threshold", .top, "1[.,]000"),
    ("Time window", .bottom, "10 seconds"),
  ]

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

  /// Taps the newest Photo Group of the favorites-and-edited Fixture, its
  /// series of three shots, and waits until the Photo Group screen shows all
  /// three, as a Photo Group of the tier named: Similar, unless the Duplicate
  /// threshold lies above the Distances of its shots.
  @MainActor
  private func openTheShots(
    of tier: String = "Similar", in app: XCUIApplication, file: StaticString = #filePath,
    line: UInt = #line
  ) {
    openThePhotoGroup(at: 0, of: tier, in: app, file: file, line: line)
  }

  /// Taps the second Photo Group of the favorites-and-edited Fixture, newest
  /// first: its second Photo, a copy saved a week later and edited, and a
  /// copy saved a month later, smaller, and marked a favorite. It waits until
  /// the Photo Group screen shows all three, as a Duplicate Photo Group.
  @MainActor
  private func openTheCopiesOfTheSecondPhoto(
    in app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line
  ) {
    openThePhotoGroup(at: 1, of: "Duplicate", in: app, file: file, line: line)
  }

  /// Taps the Photo Group of the favorites-and-edited Fixture at the place
  /// given in the list, from 0 for the newest, and waits until the
  /// Photo Group screen shows its three Photos, as a Photo Group of the tier
  /// named.
  @MainActor
  private func openThePhotoGroup(
    at index: Int, of tier: String, in app: XCUIApplication, file: StaticString, line: UInt
  ) {
    let photoGroup = app.photoGroups.element(boundBy: index)
    XCTAssertTrue(photoGroup.waitForExistence(timeout: 10), file: file, line: line)
    photoGroup.tap()
    app.assertThePhotoGroupScreenShows(photos: 3, tier: tier, file: file, line: line)
  }

  /// Asserts that the Photo Group screen ranks the three shots of the
  /// favorites-and-edited Fixture's series with the edited one at the rank
  /// given, from 1, and keeps the first-ranked alone, as the Suggestion of a
  /// Photo Group without a favorite does.
  @MainActor
  private func assertTheShots(
    rankingTheEditedOneAt rank: Int, in app: XCUIApplication, file: StaticString = #filePath,
    line: UInt = #line
  ) {
    for index in 0..<3 {
      assertGridPhoto(
        app.gridPhotos.element(boundBy: index), isKeeper: index == 0,
        status: index + 1 == rank ? ["Edited"] : [], file: file, line: line)
    }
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

  /// The number the slider shows, such as 0.5 of "0.500", by either decimal
  /// mark.
  @MainActor
  private func number(shownBy slider: XCUIElement) throws -> Double {
    let shown = try XCTUnwrap(slider.value as? String)
    return try XCTUnwrap(Double(shown.replacingOccurrences(of: ",", with: ".")), shown)
  }

  /// Flips the switch, as the User does with a tap on it, and not on its
  /// label, which a tap on the middle of its row would hit.
  @MainActor
  private func toggle(_ toggle: XCUIElement) {
    toggle.coordinate(withNormalizedOffset: CGVector(dx: 0.95, dy: 0.5)).tap()
  }
}
