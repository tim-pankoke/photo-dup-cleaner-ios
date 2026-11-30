import XCTest

// What the UI tests find on the Clusters screen, on the Cluster screen and on
// the Calibration panel, how they scroll to it, the Scan they start, whether
// one ran since the launch, how they open and close the Calibration panel and
// move its sliders, and how they leave the app: the Clusters the list shows,
// which the tests on the Stand-ins count and open, and what it shows of a
// Scan, which those tests and the tests on the simulator's own library share.

extension XCUIApplication {
  /// The Clusters the screen lists, in their order.
  @MainActor
  var clusters: XCUIElementQuery {
    descendants(matching: .any).matching(identifier: "Cluster")
  }

  /// The grid of the Cluster screen's Photos.
  @MainActor
  var grid: XCUIElement {
    descendants(matching: .any).matching(identifier: "Grid").firstMatch
  }

  /// The Photos of the Cluster screen's grid, each with its rank, score and
  /// components, in rank order.
  @MainActor
  var rankedPhotos: XCUIElementQuery {
    grid.descendants(matching: .any).matching(identifier: "Ranked Photo")
  }

  /// The running Scan's progress, "n of m", where n counts the Photos it is
  /// done with, analyzed or not, and `done` is a regular expression that
  /// matches n.
  @MainActor
  func progress(done: String, of photos: Int) -> XCUIElement {
    staticText(matching: "\(done) of \(photos)")
  }

  /// The count of a Scan that is not running, "n of m Photos analyzed",
  /// where `analyzed` is a regular expression that matches n.
  @MainActor
  func photosAnalyzed(_ analyzed: String, of photos: Int) -> XCUIElement {
    staticText(matching: "\(analyzed) of \(photos) Photos analyzed")
  }

  /// How many Photos a Scan that is not running could not analyze, such as
  /// "2 Photos could not be analyzed", where `photos` is a regular expression
  /// that matches "2 Photos".
  @MainActor
  func notAnalyzed(matching photos: String) -> XCUIElement {
    staticText(matching: "\(photos) could not be analyzed")
  }

  /// How many Photos a Scan that is not running fetched from iCloud, such as
  /// "2 Photos fetched from iCloud", where `photos` is a regular expression
  /// that matches "2 Photos".
  @MainActor
  func fetchedFromICloud(matching photos: String) -> XCUIElement {
    staticText(matching: "\(photos) fetched from iCloud")
  }

  /// Taps Scan, and waits until the Scan of the Fixture of that many Photos,
  /// each of which it can analyze, is complete.
  @MainActor
  func scanUntilItIsComplete(photos: Int, file: StaticString = #filePath, line: UInt = #line) {
    let scan = buttons["Scan"]
    XCTAssertTrue(scan.waitForExistence(timeout: 10), file: file, line: line)
    scan.tap()
    XCTAssertTrue(
      photosAnalyzed("\(photos)", of: photos).waitForExistence(timeout: 30), file: file, line: line)
  }

  /// Asserts that no Scan has run since the app launched, on the Fixture of
  /// that many Photos: the Scan button shows, and neither a running Scan nor
  /// the count of one that is not running.
  @MainActor
  func assertNoScanRanSinceTheLaunch(
    of photos: Int, file: StaticString = #filePath, line: UInt = #line
  ) {
    XCTAssertTrue(buttons["Scan"].exists, "no Scan button", file: file, line: line)
    XCTAssertFalse(staticTexts["Scanning…"].exists, "a Scan runs", file: file, line: line)
    XCTAssertFalse(
      photosAnalyzed("[0-9]+", of: photos).exists, "a Scan ran", file: file, line: line)
  }

  /// The Calibration panel's bar, which holds its title and its Done button.
  @MainActor
  var calibrationPanelBar: XCUIElement {
    navigationBars["Calibration"]
  }
}

extension XCUIElement {
  /// Swipes up on it until the element given is on the screen, up to ten
  /// times, as the User scrolls down to see it.
  @MainActor
  func scrollDown(to element: XCUIElement, file: StaticString = #filePath, line: UInt = #line) {
    for _ in 0..<10 where !element.isHittable { swipeUp() }
    XCTAssertTrue(element.isHittable, file: file, line: line)
  }

  /// Swipes down on it until the element given is on the screen, up to ten
  /// times, as the User scrolls up to see it.
  @MainActor
  func scrollUp(to element: XCUIElement, file: StaticString = #filePath, line: UInt = #line) {
    for _ in 0..<10 where !element.isHittable { swipeDown() }
    XCTAssertTrue(element.isHittable, file: file, line: line)
  }

  /// The thumbnails of Photos it shows, as far as they have loaded.
  @MainActor
  var thumbnails: XCUIElementQuery {
    images.matching(identifier: "Thumbnail")
  }

  /// The Keeper badges it shows, one on the thumbnail of each Keeper. Each
  /// one, as the text inside it, reads "Keeper", which
  /// `matching(identifier:)` would match too, so it is found by its
  /// identifier alone.
  ///
  /// Of a Photo of the Cluster screen's grid, count them, and wait on their
  /// count, not on their `firstMatch`: the Photo's frame is that of its
  /// thumbnail scaled to fill its square, wider than the square, and reaches
  /// over the badge of the Photo beside it, which `firstMatch` finds there
  /// though `count` finds none, as it found the second Photo's badge on the
  /// first once the User had unmarked the first.
  @MainActor
  var keeperBadges: XCUIElementQuery {
    descendants(matching: .any).matching(NSPredicate(format: "identifier == %@", "Keeper"))
  }

  /// The first text inside the element whose whole label the regular
  /// expression matches: on a screen of the app, in a row or a pair of it, or
  /// in iOS's alert.
  @MainActor
  func staticText(matching pattern: String) -> XCUIElement {
    staticTexts.matching(NSPredicate(format: "label MATCHES %@", pattern)).firstMatch
  }

  /// The text of a number it shows with three decimals, as the screens show
  /// a Distance, a score, a component of one and a confidence: the label
  /// given, such as "Largest Distance", and the number, such as "Largest
  /// Distance 0.213", or "0,213" by the locale, or of a confidence below 0,
  /// "Confidence -0.843". `value`, a regular expression, matches the number,
  /// by default any with three decimals; one that matches a value alone,
  /// such as "0[.,]157", takes either decimal mark.
  @MainActor
  func number(
    labelled label: String, matching value: String = "[-−]?[0-9]+[.,][0-9]{3}"
  ) -> XCUIElement {
    staticText(matching: "\(label) \(value)")
  }

  /// Drags the slider's thumb to the normalized position given, where it
  /// shows another value than it shows now, until its value has changed.
  /// XCUITest's drag on a slider of the Calibration panel now and then moves
  /// the panel in place of the thumb: the panel stretches under the finger,
  /// and the slider keeps its value, as the Similar threshold kept 0.500 on
  /// one run of `make e2e` and moved on the next. So it drags again where
  /// the value stayed, as the User would, and fails after three drags.
  @MainActor
  func adjustUntilItsValueChanges(
    toNormalizedSliderPosition position: CGFloat, file: StaticString = #filePath,
    line: UInt = #line
  ) {
    let unmoved = value as? String
    for _ in 0..<3 {
      adjust(toNormalizedSliderPosition: position)
      if value as? String != unmoved { return }
    }
    XCTFail(
      "\(label) kept its value \(unmoved ?? "nil") after three drags", file: file, line: line)
  }
}

extension XCTestCase {
  /// Taps the Calibration button on the Clusters screen, and waits until the
  /// panel shows.
  @MainActor
  func openTheCalibrationPanel(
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
  func closeTheCalibrationPanel(
    in app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line
  ) {
    app.buttons["Done"].tap()
    XCTAssertTrue(app.calibrationPanelBar.waitForNonExistence(timeout: 10), file: file, line: line)
  }

  /// Goes to the Home Screen, as the User does to leave the app, and waits
  /// until XCTest knows that the app has left the foreground, so that
  /// `activate()` brings it back.
  ///
  /// XCTest learns the app's state from the simulator, which on a busy
  /// runner tells it long after the Home Screen shows: on one run of CI it
  /// had not told it 20 seconds after, and told it that the app had ended
  /// 28 seconds after it had. So the wait allows a minute, as long as XCTest
  /// itself waits for an app to end; it returns as soon as XCTest knows.
  @MainActor
  func sendToTheBackground(_ app: XCUIApplication) {
    XCUIDevice.shared.press(.home)
    let left = expectation(
      for: NSPredicate(format: "state != %d", XCUIApplication.State.runningForeground.rawValue),
      evaluatedWith: app)
    wait(for: [left], timeout: 60)
  }
}

/// Asserts that the element shows the thumbnails of that many Photos, once
/// they have loaded.
@MainActor
func assertThumbnails(
  _ count: Int, in element: XCUIElement, file: StaticString = #filePath, line: UInt = #line
) {
  XCTAssertTrue(
    element.thumbnails.element(boundBy: count - 1).waitForExistence(timeout: 10),
    "fewer than \(count) thumbnails", file: file, line: line)
  XCTAssertEqual(element.thumbnails.count, count, file: file, line: line)
}

/// Asserts that the Cluster in the list shows its tier, its number of
/// Photos, as many thumbnails, and its largest Distance, such as "Largest
/// Distance 0.213", and that its texts and its Keeper badges lie whole within
/// its row. A row laid out wider than the list pushes them past the row's
/// edges, where they are cut off, though they are there to count all the
/// same. The thumbnails are left out of that check: each one's frame is that
/// of the thumbnail scaled to fill its square, wider than the square, and
/// those that do not fit are cut off at the row's edge (`ClusterRow`).
@MainActor
func assertCluster(
  _ cluster: XCUIElement, tier: String, photos: Int, file: StaticString = #filePath,
  line: UInt = #line
) {
  let texts = [
    ("tier \(tier)", cluster.staticTexts[tier]),
    ("\(photos) Photos", cluster.staticTexts["\(photos) Photos"]),
    ("largest Distance", cluster.number(labelled: "Largest Distance")),
  ]
  for (name, text) in texts {
    XCTAssertTrue(text.exists, "no \(name)", file: file, line: line)
  }
  assertThumbnails(photos, in: cluster, file: file, line: line)
  let badges = cluster.keeperBadges.allElementsBoundByIndex.map { ("Keeper badge", $0) }
  for (name, element) in texts + badges where element.exists {
    XCTAssertTrue(
      cluster.frame.contains(element.frame),
      "the \(name) at \(element.frame) is cut off by the edge of its row at \(cluster.frame)",
      file: file, line: line)
  }
}

/// Asserts that the Photo of the Cluster screen's grid shows its thumbnail,
/// its rank, such as "Rank 1", its score, such as "Score 0.734", the Keeper
/// badge where it is a Keeper, and the library status given, of "Favorite"
/// and "Edited".
@MainActor
func assertRankedPhoto(
  _ photo: XCUIElement, rank: Int, isKeeper: Bool, status: Set<String>,
  file: StaticString = #filePath, line: UInt = #line
) {
  assertThumbnails(1, in: photo, file: file, line: line)
  XCTAssertTrue(
    photo.staticTexts["Rank \(rank)"].exists, "no rank \(rank)", file: file, line: line)
  XCTAssertTrue(photo.number(labelled: "Score").exists, "no score", file: file, line: line)
  XCTAssertEqual(
    photo.keeperBadges.count, isKeeper ? 1 : 0, "Keeper badges", file: file, line: line)
  for label in ["Favorite", "Edited"] {
    XCTAssertEqual(
      photo.staticTexts[label].exists, status.contains(label), label, file: file, line: line)
  }
}

/// Asserts that the pair shows the thumbnails of its two Photos, their
/// Distance, such as "Distance 0.012", and their time gap, such as "Time gap
/// 90 days", or where none is given, any time gap: a pair of the Cluster
/// screen's Cluster, or a Near Miss of the Calibration panel.
@MainActor
func assertPair(
  _ pair: XCUIElement, timeGap: String? = nil, file: StaticString = #filePath, line: UInt = #line
) {
  XCTAssertTrue(pair.number(labelled: "Distance").exists, "no Distance", file: file, line: line)
  XCTAssertTrue(
    pair.staticText(matching: "Time gap \(timeGap ?? ".+")").exists,
    "no time gap \(timeGap ?? "")", file: file, line: line)
  assertThumbnails(2, in: pair, file: file, line: line)
}
