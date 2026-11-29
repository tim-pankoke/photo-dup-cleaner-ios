import XCTest

final class ClusterScreenTests: XCTestCase {
  override func setUp() {
    continueAfterFailure = false
  }

  /// The one Cluster of the copies-far-apart Fixture: its second Photo, and
  /// the copies of it saved again three months and a year later.
  @MainActor
  func testTappingTheClusterOfThreeCopiesShowsItsGridAndItsThreePairs() throws {
    let app = XCUIApplication.onStandIns(fixture: "copies-far-apart")
    app.launch()
    app.scanUntilItIsComplete(photos: 8)
    let cluster = app.clusters.firstMatch
    XCTAssertTrue(cluster.waitForExistence(timeout: 10))

    cluster.tap()

    XCTAssertTrue(app.navigationBars["Duplicate Cluster"].waitForExistence(timeout: 10))
    XCTAssertTrue(app.staticText(matching: "Largest Distance 0[.,][0-9]{2}").exists)
    assertThumbnails(3, in: app.grid)
    // Each Photo with every later one, the earlier first.
    XCTAssertTrue(app.pairs.element(boundBy: 2).waitForExistence(timeout: 10))
    XCTAssertEqual(app.pairs.count, 3)
    for (index, timeGap) in ["90 days", "365 days", "275 days"].enumerated() {
      assertPair(app.pairs.element(boundBy: index), timeGap: timeGap)
    }
    screenshot("40-the-cluster-screen-shows-its-grid-and-its-pairs")
  }

  /// The Clusters of the series Fixture, newest first: its series of four
  /// shots, taken half a minute apart, and its first Photo with its copy,
  /// saved again a month later.
  @MainActor
  func testTappingEachClusterInTheListOpensItsOwnScreen() {
    let app = XCUIApplication.onStandIns(fixture: "series")
    app.launch()
    app.scanUntilItIsComplete(photos: 12)
    XCTAssertTrue(app.clusters.element(boundBy: 1).waitForExistence(timeout: 10))

    app.clusters.element(boundBy: 1).tap()

    XCTAssertTrue(app.navigationBars["Duplicate Cluster"].waitForExistence(timeout: 10))
    assertThumbnails(2, in: app.grid)
    XCTAssertTrue(app.pairs.firstMatch.waitForExistence(timeout: 10))
    XCTAssertEqual(app.pairs.count, 1)
    assertPair(app.pairs.firstMatch, timeGap: "30 days")

    app.navigationBars.buttons["Clusters"].tap()
    XCTAssertTrue(app.clusters.firstMatch.waitForExistence(timeout: 10))
    app.clusters.firstMatch.tap()

    XCTAssertTrue(app.navigationBars["Similar Cluster"].waitForExistence(timeout: 10))
    assertThumbnails(4, in: app.grid)
    // The first shot with each later one, and the second with the third.
    let timeGaps = ["30 seconds", "1 minute", "1 minute, 30 seconds", "30 seconds"]
    XCTAssertTrue(app.pairs.element(boundBy: timeGaps.count - 1).waitForExistence(timeout: 10))
    for (index, timeGap) in timeGaps.enumerated() {
      assertPair(app.pairs.element(boundBy: index), timeGap: timeGap)
    }
    screenshot("41-a-similar-cluster-shows-the-time-gaps-between-its-shots")
  }

  /// The Stand-ins hold each Scan of the copies-far-apart Fixture once it is
  /// done with its first seven Photos, which hold its second Photo and the
  /// copy saved three months later, and not the copy saved a year later.
  /// The first launch cancels its Scan there, so that the next one shows the
  /// Cluster of the two at launch, and its Scan, held where it has only the
  /// last copy left to analyze, keeps that Cluster in the list while it
  /// runs. The trip to the background pauses the Scan and ends the hold, and
  /// the return resumes it, which adds the last copy to the Cluster.
  @MainActor
  func testAClusterOpenedWhileAScanRunsShowsThePhotoTheScanAddsToIt() {
    let app = XCUIApplication.onStandIns(fixture: "copies-far-apart", holdingTheScanAfter: 7)
    app.launch()
    let scan = app.buttons["Scan"]
    XCTAssertTrue(scan.waitForExistence(timeout: 10))
    scan.tap()
    XCTAssertTrue(app.progress(done: "7", of: 8).waitForExistence(timeout: 30))
    app.buttons["Cancel"].tap()
    XCTAssertTrue(app.staticTexts["Scan Cancelled"].waitForExistence(timeout: 10))
    app.terminate()
    app.launchAgainOnItsStore()
    XCTAssertTrue(app.clusters.firstMatch.waitForExistence(timeout: 10))
    scan.tap()
    XCTAssertTrue(app.progress(done: "7", of: 8).waitForExistence(timeout: 30))

    app.clusters.firstMatch.tap()

    XCTAssertTrue(app.navigationBars["Duplicate Cluster"].waitForExistence(timeout: 10))
    assertThumbnails(2, in: app.grid)
    XCTAssertEqual(app.pairs.count, 1)
    screenshot("42-a-cluster-opened-while-a-scan-runs")

    sendToTheBackground(app)
    app.activate()

    XCTAssertTrue(app.wait(for: .runningForeground, timeout: 10))
    assertThumbnails(3, in: app.grid)
    XCTAssertTrue(app.pairs.element(boundBy: 2).waitForExistence(timeout: 10))
    XCTAssertEqual(app.pairs.count, 3)
    XCTAssertTrue(app.navigationBars["Duplicate Cluster"].exists)
    screenshot("43-the-cluster-screen-shows-the-photo-the-scan-added-to-its-cluster")
  }

  /// Asserts that the pair shows the thumbnails of its two Photos, their
  /// Distance, such as "Distance 0.02", and their time gap, such as
  /// "Time gap 90 days".
  @MainActor
  private func assertPair(
    _ pair: XCUIElement, timeGap: String, file: StaticString = #filePath, line: UInt = #line
  ) {
    XCTAssertTrue(
      pair.staticTexts.matching(NSPredicate(format: "label MATCHES %@", "Distance 0[.,][0-9]{2}"))
        .firstMatch.exists, "no Distance", file: file, line: line)
    XCTAssertTrue(
      pair.staticTexts["Time gap \(timeGap)"].exists, "no time gap \(timeGap)", file: file,
      line: line)
    assertThumbnails(2, in: pair, file: file, line: line)
  }
}

extension XCUIApplication {
  /// The grid of the Cluster screen's Photos.
  @MainActor
  fileprivate var grid: XCUIElement {
    descendants(matching: .any).matching(identifier: "Grid").firstMatch
  }

  /// The pairs of the Cluster screen's Photos, in their order.
  @MainActor
  fileprivate var pairs: XCUIElementQuery {
    descendants(matching: .any).matching(identifier: "Pair")
  }
}
