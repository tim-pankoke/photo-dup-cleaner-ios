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
    XCTAssertTrue(app.number(labelled: "Largest Distance").exists)
    assertThumbnails(3, in: app.grid)
    // Each Photo with every later one, the earlier first.
    scrollToThePairs(3, in: app)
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
    scrollToThePairs(1, in: app)
    assertPair(app.pairs.firstMatch, timeGap: "30 days")

    app.navigationBars.buttons["Clusters"].tap()
    XCTAssertTrue(app.clusters.firstMatch.waitForExistence(timeout: 10))
    app.clusters.firstMatch.tap()

    XCTAssertTrue(app.navigationBars["Similar Cluster"].waitForExistence(timeout: 10))
    assertThumbnails(4, in: app.grid)
    // The first shot with each later one, and the second with the third, of
    // the six pairs of four shots.
    scrollToThePairs(6, in: app)
    let timeGaps = ["30 seconds", "1 minute", "1 minute, 30 seconds", "30 seconds"]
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
    scrollToThePairs(1, in: app)
    screenshot("42-a-cluster-opened-while-a-scan-runs")

    sendToTheBackground(app)
    app.activate()

    XCTAssertTrue(app.wait(for: .runningForeground, timeout: 10))
    assertThumbnails(3, in: app.grid)
    scrollToThePairs(3, in: app)
    XCTAssertTrue(app.navigationBars["Duplicate Cluster"].exists)
    screenshot("43-the-cluster-screen-shows-the-photo-the-scan-added-to-its-cluster")
  }

  /// The second of the three Clusters of the favorites-and-edited Fixture:
  /// its second Photo, a copy saved again a week later and edited, and a copy
  /// saved again a month later, smaller, and marked a favorite. They rank in
  /// the reverse of that order, though the favorite scores lowest.
  @MainActor
  func testTheFavoriteIsTheKeeperRankedAheadOfTheEditedCopy() {
    let app = XCUIApplication.onStandIns(fixture: "favorites-and-edited")
    app.launch()
    app.scanUntilItIsComplete(photos: 13)
    XCTAssertTrue(app.clusters.element(boundBy: 1).waitForExistence(timeout: 10))

    app.clusters.element(boundBy: 1).tap()

    XCTAssertTrue(app.navigationBars["Duplicate Cluster"].waitForExistence(timeout: 10))
    XCTAssertTrue(app.rankedPhotos.element(boundBy: 2).waitForExistence(timeout: 10))
    XCTAssertEqual(app.rankedPhotos.count, 3)
    let (favorite, edited, copied) = (
      app.rankedPhotos.element(boundBy: 0), app.rankedPhotos.element(boundBy: 1),
      app.rankedPhotos.element(boundBy: 2)
    )
    assertRankedPhoto(favorite, rank: 1, isKeeper: true, status: ["Favorite"])
    assertRankedPhoto(edited, rank: 2, isKeeper: false, status: ["Edited"])
    assertRankedPhoto(copied, rank: 3, isKeeper: false, status: [])
    // The copies show the same picture, so only their pixel counts differ:
    // 1600 × 1200 of the favorite's, of 4032 × 3024.
    XCTAssertTrue(favorite.number(labelled: "Pixel count", matching: "0[.,]157").exists)
    for photo in [edited, copied] {
      XCTAssertTrue(photo.number(labelled: "Pixel count", matching: "1[.,]000").exists)
    }
    for photo in [favorite, edited, copied] {
      assertComponents(["Pixel count"], of: photo)
    }
    // The favorite ranks first, though it scores lower than the second.
    XCTAssertTrue(app.number(labelled: "Confidence", matching: "[-−]0[.,]843").exists)
    XCTAssertTrue(app.number(labelled: "Largest Distance").exists)
    screenshot("44-the-favorite-is-the-keeper-ranked-ahead-of-the-edited-copy")
  }

  /// The newest of the three Clusters of the favorites-and-edited Fixture:
  /// its series of three shots, of which the third is edited, and ranks
  /// first, though it scores lowest.
  @MainActor
  func testTheEditedShotIsTheKeeperOfASeriesAndEachShotShowsItsScoreAndComponents() {
    let app = XCUIApplication.onStandIns(fixture: "favorites-and-edited")
    app.launch()
    app.scanUntilItIsComplete(photos: 13)
    XCTAssertTrue(app.clusters.firstMatch.waitForExistence(timeout: 10))

    app.clusters.firstMatch.tap()

    XCTAssertTrue(app.navigationBars["Similar Cluster"].waitForExistence(timeout: 10))
    XCTAssertTrue(app.rankedPhotos.element(boundBy: 2).waitForExistence(timeout: 10))
    XCTAssertEqual(app.rankedPhotos.count, 3)
    assertRankedPhoto(
      app.rankedPhotos.element(boundBy: 0), rank: 1, isKeeper: true, status: ["Edited"])
    for (index, rank) in [(1, 2), (2, 3)] {
      assertRankedPhoto(
        app.rankedPhotos.element(boundBy: index), rank: rank, isKeeper: false, status: [])
    }
    // The shots differ in what they show, and so in their sharpness and
    // aesthetics; the Stand-in analyzer finds no face.
    for index in 0..<3 {
      assertComponents(["Sharpness", "Aesthetics"], of: app.rankedPhotos.element(boundBy: index))
    }
    XCTAssertTrue(app.number(labelled: "Confidence").exists)
    screenshot(
      "45-the-edited-shot-is-the-keeper-of-its-series-with-each-shots-score-and-components")
  }

  /// The oldest of the three Clusters of the favorites-and-edited Fixture:
  /// its first Photo and two copies of it, both marked favorites, the second
  /// saved again at 2016 × 1512. Both favorites are Keepers, and rank by
  /// their scores ahead of the first Photo, though it scores higher than the
  /// smaller one (spec 0001, user story 43).
  @MainActor
  func testEveryFavoriteOfAClusterIsAKeeperThoughOneScoresLowerThanAPhotoNotKept() {
    let app = XCUIApplication.onStandIns(fixture: "favorites-and-edited")
    app.launch()
    app.scanUntilItIsComplete(photos: 13)
    XCTAssertTrue(app.clusters.element(boundBy: 2).waitForExistence(timeout: 10))

    app.clusters.element(boundBy: 2).tap()

    XCTAssertTrue(app.navigationBars["Duplicate Cluster"].waitForExistence(timeout: 10))
    XCTAssertTrue(app.rankedPhotos.element(boundBy: 2).waitForExistence(timeout: 10))
    XCTAssertEqual(app.rankedPhotos.count, 3)
    let (favorite, smallerFavorite, first) = (
      app.rankedPhotos.element(boundBy: 0), app.rankedPhotos.element(boundBy: 1),
      app.rankedPhotos.element(boundBy: 2)
    )
    assertRankedPhoto(favorite, rank: 1, isKeeper: true, status: ["Favorite"])
    assertRankedPhoto(smallerFavorite, rank: 2, isKeeper: true, status: ["Favorite"])
    assertRankedPhoto(first, rank: 3, isKeeper: false, status: [])
    // The copies show the same picture, so only their pixel counts differ:
    // the smaller favorite's is a quarter of the others'.
    for photo in [favorite, first] {
      XCTAssertTrue(photo.number(labelled: "Score", matching: "1[.,]000").exists)
    }
    XCTAssertTrue(smallerFavorite.number(labelled: "Score", matching: "0[.,]250").exists)
    XCTAssertTrue(app.number(labelled: "Confidence", matching: "0[.,]750").exists)
    screenshot("46-every-favorite-of-a-cluster-is-a-keeper")
  }

  /// Asserts that the ranked Photo shows its thumbnail, its rank, such as
  /// "Rank 1", its score, such as "Score 0.734", the Keeper badge where it
  /// is a Keeper, and the library status given, of "Favorite" and "Edited".
  @MainActor
  private func assertRankedPhoto(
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

  /// Asserts that the ranked Photo shows its score of each of the
  /// components given, those that count in its Cluster, such as "Sharpness
  /// 0.812", and of every other one, that it does not count.
  @MainActor
  private func assertComponents(
    _ thatCount: Set<String>, of photo: XCUIElement, file: StaticString = #filePath,
    line: UInt = #line
  ) {
    for component in ["Face quality", "Sharpness", "Aesthetics", "Pixel count"] {
      XCTAssertEqual(
        photo.number(labelled: component).exists, thatCount.contains(component),
        "\(component) counted", file: file, line: line)
      XCTAssertEqual(
        photo.staticTexts["\(component) not counted"].exists, !thatCount.contains(component),
        "\(component) not counted", file: file, line: line)
    }
  }

  /// Scrolls the Cluster screen down, as the User does to see the pairs
  /// below its grid, until the last of the `count` pairs of its Cluster can
  /// be tapped, swiping at most five times; and asserts that the screen
  /// shows all of them at once.
  @MainActor
  private func scrollToThePairs(
    _ count: Int, in app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line
  ) {
    let last = app.pairs.element(boundBy: count - 1)
    for _ in 0..<5 where !(last.exists && last.isHittable) {
      app.swipeUp()
    }
    XCTAssertTrue(
      last.waitForExistence(timeout: 10), "fewer than \(count) pairs", file: file, line: line)
    XCTAssertEqual(app.pairs.count, count, file: file, line: line)
  }

  /// Asserts that the pair shows the thumbnails of its two Photos, their
  /// Distance, such as "Distance 0.012", and their time gap, such as
  /// "Time gap 90 days".
  @MainActor
  private func assertPair(
    _ pair: XCUIElement, timeGap: String, file: StaticString = #filePath, line: UInt = #line
  ) {
    XCTAssertTrue(
      pair.number(labelled: "Distance").exists, "no Distance", file: file, line: line)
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

  /// The Photos of the Cluster screen's grid, each with its rank, score and
  /// components, in rank order.
  @MainActor
  fileprivate var rankedPhotos: XCUIElementQuery {
    grid.descendants(matching: .any).matching(identifier: "Ranked Photo")
  }
}
