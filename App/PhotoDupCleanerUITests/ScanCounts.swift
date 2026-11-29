import XCTest

/// The queries for what the Clusters screen shows of a Scan and the Clusters
/// it found, which the UI tests on the Stand-ins and on the simulator's own
/// library share.
extension XCUIApplication {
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

  /// The Clusters the screen lists, by the accessibility identifier that
  /// each Cluster's row carries (`ClustersView`), so that no other text that
  /// names a tier, such as a filter by tier, counts as a Cluster.
  @MainActor
  var clusters: XCUIElementQuery {
    descendants(matching: .any).matching(identifier: "Cluster")
  }
}

extension XCUIElement {
  /// The first text inside the element whose whole label the regular
  /// expression matches: on a screen of the app, or in iOS's alert.
  @MainActor
  func staticText(matching pattern: String) -> XCUIElement {
    staticTexts.matching(NSPredicate(format: "label MATCHES %@", pattern)).firstMatch
  }
}
