import XCTest

// The Calibration panel (spec 0001, Settings and The screens), which the
// Clusters screen opens: its sliders, each showing its value, and its
// switches, each change of which groups and ranks again at once, without a
// Scan; its Near Misses; and its settings, kept across launches. Mostly on
// the near-misses Fixture: a series of four shots, which forms a Similar
// Cluster, and a fifth, taken once the camera had moved, which lies from
// 0.55 to 0.65 from each of them: a Near Miss of each under the default
// Similar threshold of 0.5. What ranks again, and every setting kept across
// launches, on the favorites-and-edited Fixture: its series of three shots,
// of which the third is edited, and its second Photo, with a copy edited and
// a copy marked a favorite.
final class CalibrationTests: XCTestCase {
  override func setUp() {
    continueAfterFailure = false
  }

  @MainActor
  func testThePanelOpensFromTheClustersScreenWithEverySettingAtItsDefault() {
    let app = XCUIApplication.onStandIns(fixture: "near-misses")
    app.launch()
    XCTAssertTrue(app.staticTexts["No Clusters Yet"].waitForExistence(timeout: 10))

    openTheCalibrationPanel(in: app)

    assertSlider("Duplicate threshold", shows: "0[.,]100", in: app)
    assertSlider("Similar threshold", shows: "0[.,]500", in: app)
    assertSlider("Time window", shows: "2 minutes", in: app)
    screenshot("70-the-calibration-panel-opens-from-the-clusters-screen")

    pullUpThePanel(in: app)
    for (weight, value) in [
      ("Face quality", "0[.,]35"), ("Sharpness", "0[.,]25"), ("Aesthetics", "0[.,]25"),
      ("Pixel count", "0[.,]15"),
    ] {
      app.scrollDown(to: app.sliders[weight])
      assertSlider(weight, shows: value, in: app)
    }
    let preferEdited = app.switches["Prefer edited Photos"]
    let groupScreenshots = app.switches["Group screenshots"]
    app.scrollDown(to: groupScreenshots)
    XCTAssertEqual(preferEdited.value as? String, "1")
    XCTAssertEqual(groupScreenshots.value as? String, "0")
    screenshot("71-the-weights-and-the-switches-at-their-defaults")
    // Before the first Scan, no Photos are grouped, and so none is a Near
    // Miss.
    app.scrollDown(to: app.staticTexts["No Near Misses"])
    XCTAssertFalse(app.nearMisses.firstMatch.exists)
    screenshot("72-before-the-first-scan-the-panel-lists-no-near-misses")

    closeTheCalibrationPanel(in: app)

    XCTAssertTrue(app.staticTexts["No Clusters Yet"].exists)
  }

  @MainActor
  func testTheDuplicateThresholdMovedPastTheSimilarThresholdMovesItToo() throws {
    let app = XCUIApplication.onStandIns(fixture: "near-misses")
    app.launch()
    openTheCalibrationPanel(in: app)
    let duplicate = app.sliders["Duplicate threshold"]
    let similar = app.sliders["Similar threshold"]

    similar.adjust(toNormalizedSliderPosition: 0.3)
    let similarBefore = try number(shownBy: similar)
    XCTAssertLessThan(similarBefore, 0.4)
    duplicate.adjust(toNormalizedSliderPosition: 1)

    // The Duplicate threshold near its top of 0.5 raised the Similar one to
    // it.
    let raised = try number(shownBy: duplicate)
    XCTAssertGreaterThan(raised, similarBefore)
    XCTAssertEqual(try number(shownBy: similar), raised)
    screenshot("73-the-duplicate-threshold-raised-past-the-similar-raises-it-too")

    similar.adjust(toNormalizedSliderPosition: 0.2)

    let lowered = try number(shownBy: similar)
    XCTAssertLessThan(lowered, 0.5)
    XCTAssertEqual(try number(shownBy: duplicate), lowered)
    screenshot("74-the-similar-threshold-lowered-past-the-duplicate-lowers-it-too")
  }

  @MainActor
  func testThePanelListsTheNearMissesEachWithBothThumbnailsAndItsDistance() {
    let app = XCUIApplication.onStandIns(fixture: "near-misses")
    app.launch()
    app.scanUntilItIsComplete(photos: 9)
    assertTheSeries(of: 4, in: app)

    openTheCalibrationPanel(in: app)
    pullUpThePanel(in: app)

    // The shot after the camera moved, with each of the four shots.
    let last = app.nearMisses.element(boundBy: 3)
    app.scrollDown(to: last)
    XCTAssertEqual(app.nearMisses.count, 4)
    for index in 0..<4 {
      assertPair(app.nearMisses.element(boundBy: index))
    }
    XCTAssertFalse(app.staticTexts["No Near Misses"].exists)
    screenshot("75-the-near-misses-each-with-both-thumbnails-and-its-distance")

    // Below them, what they are, with the band and the limit of spec 0001,
    // as the Distances on the panel show them.
    let explanation = app.staticTexts.matching(
      NSPredicate(
        format: "label MATCHES %@",
        ".*at most 0[.,]200 above the Similar threshold, closest first, and at most 200\\..*")
    ).firstMatch
    app.scrollDown(to: explanation)
    // Hittable once its first line shows; the screenshot shows all of it.
    for _ in 0..<3 where !app.frame.contains(explanation.frame) { app.swipeUp() }
    XCTAssertTrue(app.frame.contains(explanation.frame))
    screenshot("80-below-the-near-misses-their-band-and-their-limit")
  }

  @MainActor
  func testALooserSimilarThresholdAddsAPhotoToAClusterAtOnceWithoutAScan() throws {
    let app = XCUIApplication.onStandIns(fixture: "near-misses")
    app.launch()
    app.scanUntilItIsComplete(photos: 9)
    assertTheSeries(of: 4, in: app)
    openTheCalibrationPanel(in: app)

    let similar = app.sliders["Similar threshold"]
    similar.adjust(toNormalizedSliderPosition: 0.8)

    XCTAssertGreaterThan(try number(shownBy: similar), 0.7)
    // The Clusters screen above the panel shows the Cluster gain the shot
    // after the camera moved.
    assertTheSeries(of: 5, in: app)
    screenshot("76-a-looser-similar-threshold-adds-a-photo-to-the-cluster-at-once")

    closeTheCalibrationPanel(in: app)

    assertTheSeries(of: 5, in: app)
    assertNoScanRanSinceTheLast(of: 9, in: app)
    screenshot("77-the-cluster-holds-the-fifth-shot-without-a-new-scan")
  }

  /// The screenshots Fixture: four different Photos, a copy of the second,
  /// a screenshot of the second, and two screenshots of one screen, taken
  /// an hour after the fourth Photo.
  @MainActor
  func testSwitchingScreenshotsOnGroupsThemAtOnce() {
    let app = XCUIApplication.onStandIns(fixture: "screenshots")
    app.launch()
    app.scanUntilItIsComplete(photos: 8)
    XCTAssertTrue(app.clusters.firstMatch.waitForExistence(timeout: 10))
    XCTAssertEqual(app.clusters.count, 1)
    openTheCalibrationPanel(in: app)
    pullUpThePanel(in: app)
    let groupScreenshots = app.switches["Group screenshots"]
    app.scrollDown(to: groupScreenshots)

    toggle(groupScreenshots)

    XCTAssertEqual(groupScreenshots.value as? String, "1")
    closeTheCalibrationPanel(in: app)
    // Newest first: the two screenshots of one screen, and the second Photo
    // with its copy and the screenshot of it.
    XCTAssertTrue(app.clusters.element(boundBy: 1).waitForExistence(timeout: 10))
    XCTAssertEqual(app.clusters.count, 2)
    for (index, photos) in [2, 3].enumerated() {
      assertCluster(app.clusters.element(boundBy: index), tier: "Duplicate", photos: photos)
    }
    assertNoScanRanSinceTheLast(of: 8, in: app)
    screenshot("78-with-screenshots-grouped-they-join-the-clusters-at-once")
  }

  /// The series of the favorites-and-edited Fixture, whose third shot is
  /// edited: preferred, it ranks first, though it scores lowest of the
  /// three (spec 0001, user stories 46 and 47).
  @MainActor
  func testSwitchingEditedPhotosOffLetsTheScoreAloneRankAtOnce() throws {
    let app = XCUIApplication.onStandIns(fixture: "favorites-and-edited")
    app.launch()
    app.scanUntilItIsComplete(photos: 13)
    openTheShots(in: app)
    assertTheShots(rankingTheEditedOneAt: 1, in: app)
    let preferred = try scoresOfTheRankedPhotos(in: app)
    XCTAssertNotEqual(preferred, preferred.sorted(by: >), "\(preferred)")
    app.navigationBars.buttons["Clusters"].tap()
    openTheCalibrationPanel(in: app)
    pullUpThePanel(in: app)
    let preferEdited = app.switches["Prefer edited Photos"]
    app.scrollDown(to: preferEdited)

    toggle(preferEdited)

    XCTAssertEqual(preferEdited.value as? String, "0")
    closeTheCalibrationPanel(in: app)
    assertNoScanRanSinceTheLast(of: 13, in: app)
    openTheShots(in: app)
    // The score alone ranks them: the edited shot last, and the Keeper, the
    // first-ranked, scores highest.
    assertTheShots(rankingTheEditedOneAt: 3, in: app)
    let scores = try scoresOfTheRankedPhotos(in: app)
    XCTAssertEqual(scores, scores.sorted(by: >))
    screenshot("81-with-edited-photos-not-preferred-the-score-alone-ranks-a-series-at-once")
  }

  /// The series of the favorites-and-edited Fixture, as its scores alone
  /// rank it, with edited Photos not preferred: its edited third shot
  /// scores lowest of the three under the default weights, and highest
  /// while sharpness counts for nothing, on its aesthetics (spec 0001, user
  /// stories 58 and 59).
  @MainActor
  func testAWeightMovedRanksAgainAtOnce() throws {
    let app = XCUIApplication.onStandIns(fixture: "favorites-and-edited")
    app.launch()
    app.scanUntilItIsComplete(photos: 13)
    openTheCalibrationPanel(in: app)
    pullUpThePanel(in: app)
    let preferEdited = app.switches["Prefer edited Photos"]
    app.scrollDown(to: preferEdited)
    toggle(preferEdited)
    closeTheCalibrationPanel(in: app)
    openTheShots(in: app)
    assertTheShots(rankingTheEditedOneAt: 3, in: app)
    app.navigationBars.buttons["Clusters"].tap()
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
    let scores = try scoresOfTheRankedPhotos(in: app)
    XCTAssertEqual(scores, scores.sorted(by: >))
    screenshot("83-a-weight-moved-makes-another-photo-the-keeper-at-once")
  }

  /// Every setting moved on the panel to an end of its range away from its
  /// default, and kept across launches (spec 0001, user story 62), on the
  /// favorites-and-edited Fixture. The shots of its series lie from 0.1 to
  /// 0.3 apart: with the Duplicate threshold at its top of 0.5, they form a
  /// Duplicate Cluster. With edited Photos not preferred and sharpness
  /// counting for nothing, aesthetics alone ranks them, the edited third
  /// shot first, as `testAWeightMovedRanksAgainAtOnce` shows; preferred, the
  /// edited shot would rank first all the same. So the switch shows on the
  /// Fixture's second Photo and its edited copy, which score the same: with
  /// edited Photos not preferred, the copy, saved a week later, ranks behind
  /// the Photo it copies, and preferred, ahead of it. The other settings
  /// change nothing on that Fixture, and show on the panel alone.
  @MainActor
  func testEverySettingIsKeptAcrossLaunches() throws {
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

    // At launch, without a Scan, the Clusters are grouped and ranked with
    // the settings kept: the series as a Duplicate.
    let series = app.clusters.firstMatch
    XCTAssertTrue(series.waitForExistence(timeout: 10))
    XCTAssertEqual(app.clusters.count, 3)
    assertCluster(series, tier: "Duplicate", photos: 3)
    app.assertNoScanRanSinceTheLaunch(of: 13)
    screenshot("84-at-launch-the-clusters-are-grouped-with-the-settings-kept-without-a-scan")
    // The weights kept rank the edited shot first on its score.
    openTheShots(of: "Duplicate", in: app)
    assertTheShots(rankingTheEditedOneAt: 1, in: app)
    let scores = try scoresOfTheRankedPhotos(in: app)
    XCTAssertEqual(scores, scores.sorted(by: >))
    screenshot("85-at-launch-the-weights-kept-rank-the-edited-shot-first")
    app.navigationBars.buttons["Clusters"].tap()
    // The switch kept ranks the edited copy behind the Photo it copies.
    openTheCopiesOfTheSecondPhoto(in: app)
    let statuses: [Set<String>] = [["Favorite"], [], ["Edited"]]
    for (index, status) in statuses.enumerated() {
      assertRankedPhoto(
        app.rankedPhotos.element(boundBy: index), rank: index + 1, isKeeper: index == 0,
        status: status)
    }
    screenshot("86-at-launch-the-switch-kept-ranks-the-edited-copy-behind-the-photo-it-copies")
    app.navigationBars.buttons["Clusters"].tap()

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
    ("Prefer edited Photos", "0"), ("Group screenshots", "1"),
  ]

  /// Drags the slider's thumb past the end of its range given, as the User
  /// pushes a slider all the way, so that it stops at that end:
  /// `adjust(toNormalizedSliderPosition:)` to an end stopped a step short of
  /// it now and then, as at 0.05 of a weight, or did not move the slider at
  /// all, as the pixel count's from its default of 0.15 to 0.
  @MainActor
  private func pushAllTheWay(_ slider: XCUIElement, to end: End, in app: XCUIApplication) {
    let thumb = slider.coordinate(
      withNormalizedOffset: CGVector(dx: slider.normalizedSliderPosition, dy: 0.5))
    let frame = slider.frame
    let past =
      switch end {
      case .bottom: app.point(x: frame.minX - 16, y: frame.midY)
      case .top: app.point(x: frame.maxX + 16, y: frame.midY)
      }

    thumb.press(forDuration: 0.2, thenDragTo: past, withVelocity: .slow, thenHoldForDuration: 0.1)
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

  /// Taps the Calibration button on the Clusters screen, and waits until the
  /// panel shows.
  @MainActor
  private func openTheCalibrationPanel(
    in app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line
  ) {
    let button = app.buttons["Calibration"]
    XCTAssertTrue(button.waitForExistence(timeout: 10), file: file, line: line)
    button.tap()
    XCTAssertTrue(app.calibrationPanelBar.waitForExistence(timeout: 10), file: file, line: line)
    XCTAssertTrue(
      app.sliders["Similar threshold"].waitForExistence(timeout: 10), file: file, line: line)
  }

  /// Taps Done on the Calibration panel, and waits until the panel is gone.
  @MainActor
  private func closeTheCalibrationPanel(
    in app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line
  ) {
    app.buttons["Done"].tap()
    XCTAssertTrue(app.calibrationPanelBar.waitForNonExistence(timeout: 10), file: file, line: line)
  }

  /// Asserts that the Clusters screen shows the counts of the last Scan, of
  /// that many Photos, each analyzed, and no Scan running: none ran since.
  @MainActor
  private func assertNoScanRanSinceTheLast(
    of photos: Int, in app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line
  ) {
    XCTAssertTrue(app.photosAnalyzed("\(photos)", of: photos).exists, file: file, line: line)
    XCTAssertFalse(app.staticTexts["Scanning…"].exists, file: file, line: line)
  }

  /// Taps the newest Cluster of the favorites-and-edited Fixture, its series
  /// of three shots, and waits until the Cluster screen shows all three, as
  /// a Cluster of the tier named: Similar, unless the Duplicate threshold
  /// lies above the Distances of its shots.
  @MainActor
  private func openTheShots(
    of tier: String = "Similar", in app: XCUIApplication, file: StaticString = #filePath,
    line: UInt = #line
  ) {
    openTheCluster(at: 0, of: tier, in: app, file: file, line: line)
  }

  /// Taps the second Cluster of the favorites-and-edited Fixture, newest
  /// first: its second Photo, a copy saved a week later and edited, and a
  /// copy saved a month later, smaller, and marked a favorite. It waits until
  /// the Cluster screen shows all three, as a Duplicate Cluster.
  @MainActor
  private func openTheCopiesOfTheSecondPhoto(
    in app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line
  ) {
    openTheCluster(at: 1, of: "Duplicate", in: app, file: file, line: line)
  }

  /// Taps the Cluster of the favorites-and-edited Fixture at the place
  /// given in the list, from 0 for the newest, and waits until the Cluster
  /// screen shows its three Photos, as a Cluster of the tier named.
  @MainActor
  private func openTheCluster(
    at index: Int, of tier: String, in app: XCUIApplication, file: StaticString, line: UInt
  ) {
    let cluster = app.clusters.element(boundBy: index)
    XCTAssertTrue(cluster.waitForExistence(timeout: 10), file: file, line: line)
    cluster.tap()
    XCTAssertTrue(
      app.navigationBars["\(tier) Cluster"].waitForExistence(timeout: 10), file: file, line: line)
    XCTAssertTrue(
      app.rankedPhotos.element(boundBy: 2).waitForExistence(timeout: 10), file: file, line: line)
    XCTAssertEqual(app.rankedPhotos.count, 3, file: file, line: line)
  }

  /// Asserts that the Cluster screen ranks the three shots of the
  /// favorites-and-edited Fixture's series with the edited one at the rank
  /// given, from 1, and keeps the first-ranked alone, as the Suggestion of a
  /// Cluster without a favorite does.
  @MainActor
  private func assertTheShots(
    rankingTheEditedOneAt rank: Int, in app: XCUIApplication, file: StaticString = #filePath,
    line: UInt = #line
  ) {
    for index in 0..<3 {
      assertRankedPhoto(
        app.rankedPhotos.element(boundBy: index), rank: index + 1, isKeeper: index == 0,
        status: index + 1 == rank ? ["Edited"] : [], file: file, line: line)
    }
  }

  /// The scores the Cluster screen shows of its Photos, in rank order.
  @MainActor
  private func scoresOfTheRankedPhotos(in app: XCUIApplication) throws -> [Double] {
    try (0..<app.rankedPhotos.count).map { index in
      let shown = app.rankedPhotos.element(boundBy: index).number(labelled: "Score").label
      return try number(in: String(try XCTUnwrap(shown.split(separator: " ").last, shown)))
    }
  }

  /// Pulls the panel up from half the screen to the whole of it, as the User
  /// does to see more of it, so that a swipe on the screen scrolls the panel:
  /// it drags the panel's bar to the top of the screen and holds it there.
  /// A swipe on the bar flicks it up by its own height alone, some 40
  /// points, and the panel took that for a pull now and then only, on CI's
  /// runner not even in three swipes.
  @MainActor
  private func pullUpThePanel(
    in app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line
  ) {
    let bar = app.calibrationPanelBar

    bar.dragAndHold(to: app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.1)))

    XCTAssertLessThan(
      bar.frame.minY, app.frame.height / 4, "the panel is not pulled up", file: file, line: line)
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
    try number(in: try XCTUnwrap(slider.value as? String))
  }

  /// The number of the text given, such as 0.5 of "0.500", by either
  /// decimal mark.
  private func number(in shown: String) throws -> Double {
    try XCTUnwrap(Double(shown.replacingOccurrences(of: ",", with: ".")), shown)
  }

  /// Flips the switch, as the User does with a tap on it, and not on its
  /// label, which a tap on the middle of its row would hit.
  @MainActor
  private func toggle(_ toggle: XCUIElement) {
    toggle.coordinate(withNormalizedOffset: CGVector(dx: 0.95, dy: 0.5)).tap()
  }

  /// Asserts that the Clusters screen lists one Cluster, the Similar Cluster
  /// of the near-misses Fixture's series, of that many Photos: its four
  /// shots, or with the shot after the camera moved, five, more than fit in
  /// its row.
  @MainActor
  private func assertTheSeries(
    of photos: Int, in app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line
  ) {
    let cluster = app.clusters.firstMatch
    XCTAssertTrue(cluster.waitForExistence(timeout: 10), file: file, line: line)
    XCTAssertTrue(
      cluster.staticTexts["\(photos) Photos"].waitForExistence(timeout: 10), file: file,
      line: line)
    XCTAssertEqual(app.clusters.count, 1, file: file, line: line)
    assertCluster(cluster, tier: "Similar", photos: photos, file: file, line: line)
  }
}

extension XCUIApplication {
  /// The Near Misses the Calibration panel lists, in their order.
  @MainActor
  fileprivate var nearMisses: XCUIElementQuery {
    descendants(matching: .any).matching(identifier: "Near Miss")
  }

  /// The Calibration panel's bar, which holds its title and its Done button.
  @MainActor
  fileprivate var calibrationPanelBar: XCUIElement {
    navigationBars["Calibration"]
  }

  /// The point on the screen at the distances given from its top left
  /// corner, in points, as an element's frame gives them.
  @MainActor
  fileprivate func point(x: CGFloat, y: CGFloat) -> XCUICoordinate {
    coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: x, dy: y))
  }
}

extension XCUIElement {
  /// Drags the element by its middle to the point given, and holds it there
  /// before letting go, as the User drags the panel or its content to where
  /// it is to stay: let go at once, it would fling on by a distance of its
  /// own.
  @MainActor
  fileprivate func dragAndHold(to point: XCUICoordinate) {
    coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).press(
      forDuration: 0.1, thenDragTo: point, withVelocity: .slow, thenHoldForDuration: 0.3)
  }
}
