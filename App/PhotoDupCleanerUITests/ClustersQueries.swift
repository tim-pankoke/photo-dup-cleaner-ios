import XCTest

// What the tests of the Clusters screen and of the Cluster screen find on
// them, and the Scan they start.

extension XCUIApplication {
  /// The Clusters the screen lists, in their order.
  @MainActor
  var clusters: XCUIElementQuery {
    descendants(matching: .any).matching(identifier: "Cluster")
  }

  /// The count of a Scan that is not running, "n of m Photos analyzed",
  /// where `analyzed` is a regular expression that matches n.
  @MainActor
  func photosAnalyzed(_ analyzed: String, of photos: Int) -> XCUIElement {
    staticText(matching: "\(analyzed) of \(photos) Photos analyzed")
  }

  /// The first text whose whole label the regular expression matches.
  @MainActor
  func staticText(matching pattern: String) -> XCUIElement {
    staticTexts.matching(NSPredicate(format: "label MATCHES %@", pattern)).firstMatch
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
