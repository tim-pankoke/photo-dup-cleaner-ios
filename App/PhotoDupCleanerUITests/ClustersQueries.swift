import XCTest

// What the tests of the Clusters screen and of the Cluster screen find on
// them, the Scan they start, and how they leave the app.

extension XCUIApplication {
  /// The Clusters the screen lists, in their order.
  @MainActor
  var clusters: XCUIElementQuery {
    descendants(matching: .any).matching(identifier: "Cluster")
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
}

extension XCUIElement {
  /// The thumbnails of Photos it shows, as far as they have loaded.
  @MainActor
  var thumbnails: XCUIElementQuery {
    images.matching(identifier: "Thumbnail")
  }

  /// The first text it shows whose whole label the regular expression
  /// matches.
  @MainActor
  func staticText(matching pattern: String) -> XCUIElement {
    staticTexts.matching(NSPredicate(format: "label MATCHES %@", pattern)).firstMatch
  }

  /// The text of a Distance it shows, as every screen shows one: the label
  /// given, such as "Largest Distance", and the Distance with three
  /// decimals, such as "Largest Distance 0.213", or "0,213" by the locale.
  @MainActor
  func distance(labelled label: String) -> XCUIElement {
    staticText(matching: "\(label) [0-9]+[.,][0-9]{3}")
  }
}

extension XCTestCase {
  /// Goes to the Home Screen, as the User does to leave the app, and waits
  /// until the app has left the foreground.
  @MainActor
  func sendToTheBackground(_ app: XCUIApplication) {
    XCUIDevice.shared.press(.home)
    let left = expectation(
      for: NSPredicate(format: "state != %d", XCUIApplication.State.runningForeground.rawValue),
      evaluatedWith: app)
    wait(for: [left], timeout: 10)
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
