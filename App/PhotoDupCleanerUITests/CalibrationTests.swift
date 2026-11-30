import XCTest

// The Calibration panel (spec 0001, Settings and The screens), which the
// Clusters screen opens: its sliders, each showing its value, and its
// switches, each change of which groups and ranks again at once, without a
// Scan; its Near Misses; and its settings, kept across launches. Mostly on
// the near-misses Fixture: a series of four shots, which forms a Similar
// Cluster, and a fifth, taken once the camera had moved, which lies from
// 0.55 to 0.65 from each of them: a Near Miss of each under the default
// Similar threshold of 0.5.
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

    app.buttons["Done"].tap()

    XCTAssertTrue(app.navigationBars["Calibration"].waitForNonExistence(timeout: 10))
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
    XCTAssertTrue(app.clusters.firstMatch.staticTexts["5 Photos"].waitForExistence(timeout: 10))
    screenshot("76-a-looser-similar-threshold-adds-a-photo-to-the-cluster-at-once")

    app.buttons["Done"].tap()

    XCTAssertTrue(app.navigationBars["Calibration"].waitForNonExistence(timeout: 10))
    assertTheSeries(of: 5, in: app)
    // No Scan ran since: the screen shows the counts of the last one.
    XCTAssertTrue(app.photosAnalyzed("9", of: 9).exists)
    XCTAssertFalse(app.staticTexts["Scanning…"].exists)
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
    app.buttons["Done"].tap()
    XCTAssertTrue(app.navigationBars["Calibration"].waitForNonExistence(timeout: 10))
    // Newest first: the two screenshots of one screen, and the second Photo
    // with its copy and the screenshot of it.
    XCTAssertTrue(app.clusters.element(boundBy: 1).waitForExistence(timeout: 10))
    XCTAssertEqual(app.clusters.count, 2)
    for (index, photos) in [2, 3].enumerated() {
      let cluster = app.clusters.element(boundBy: index)
      XCTAssertTrue(cluster.staticTexts["Duplicate"].exists)
      XCTAssertTrue(cluster.staticTexts["\(photos) Photos"].exists)
      assertThumbnails(photos, in: cluster)
    }
    XCTAssertFalse(app.staticTexts["Scanning…"].exists)
    screenshot("78-with-screenshots-grouped-they-join-the-clusters-at-once")
  }

  @MainActor
  func testTheSettingsAreKeptAcrossLaunches() throws {
    let app = XCUIApplication.onStandIns(fixture: "near-misses")
    app.launch()
    app.scanUntilItIsComplete(photos: 9)
    openTheCalibrationPanel(in: app)
    let similar = app.sliders["Similar threshold"]
    similar.adjust(toNormalizedSliderPosition: 0.8)
    let loosened = try XCTUnwrap(similar.value as? String)
    pullUpThePanel(in: app)
    let preferEdited = app.switches["Prefer edited Photos"]
    app.scrollDown(to: preferEdited)
    toggle(preferEdited)
    XCTAssertEqual(preferEdited.value as? String, "0")
    app.buttons["Done"].tap()
    assertTheSeries(of: 5, in: app)
    app.terminate()

    app.launchAgainOnItsStore()

    // At launch, without a Scan, the Clusters are grouped with the settings
    // kept.
    assertTheSeries(of: 5, in: app)
    XCTAssertFalse(app.staticTexts["Scanning…"].exists)
    openTheCalibrationPanel(in: app)
    XCTAssertEqual(similar.value as? String, loosened)
    pullUpThePanel(in: app)
    app.scrollDown(to: preferEdited)
    XCTAssertEqual(preferEdited.value as? String, "0")
    screenshot("79-the-settings-are-kept-across-launches")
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
    XCTAssertTrue(
      app.navigationBars["Calibration"].waitForExistence(timeout: 10), file: file, line: line)
    XCTAssertTrue(
      app.sliders["Similar threshold"].waitForExistence(timeout: 10), file: file, line: line)
  }

  /// Pulls the panel up from half the screen to the whole of it, as the User
  /// does to see more of it, so that a swipe on the screen scrolls the panel.
  @MainActor
  private func pullUpThePanel(
    in app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line
  ) {
    let bar = app.navigationBars["Calibration"]
    func isPulledUp() -> Bool {
      bar.frame.minY < app.frame.height / 4
    }
    for _ in 0..<3 where !isPulledUp() {
      bar.swipeUp()
    }
    XCTAssertTrue(isPulledUp(), "the panel is not pulled up", file: file, line: line)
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

  /// Asserts that the Clusters screen lists one Cluster, the Similar Cluster
  /// of the near-misses Fixture's series, of that many Photos: its four
  /// shots, or with the shot after the camera moved, five.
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
    XCTAssertTrue(cluster.staticTexts["Similar"].exists, file: file, line: line)
    assertThumbnails(photos, in: cluster, file: file, line: line)
  }
}

extension XCUIApplication {
  /// The Near Misses the Calibration panel lists, in their order.
  @MainActor
  fileprivate var nearMisses: XCUIElementQuery {
    descendants(matching: .any).matching(identifier: "Near Miss")
  }
}
