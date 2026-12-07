import XCTest

// What the UI tests find in the full-screen view, and how they open it from
// the Photo Group screen and close it again: which Photo it shows, by its
// dots, its title and its Original, of any Photo Group and of the
// copies-far-apart Fixture's, and the bar below the Photo, with the
// heart of a favorite and the Keep button. The tests on the Stand-ins and
// on the simulator's own library share them.

extension XCUIApplication {
  /// The dots below the Photo in the full-screen view, which show which of its
  /// Photo Group's Photos it shows, and read as "page 2 of 3".
  @MainActor
  var pageIndicator: XCUIElement {
    pageIndicators.firstMatch
  }

  /// The bar below the Photo in the full-screen view, which holds its Keep
  /// button (`keepToggle`) and the heart of a favorite. The Photo Group
  /// screen, which the full-screen view covers, stays among the elements
  /// XCTest finds, with a Keep checkmark on each Photo, so a query for the
  /// full-screen view's looks in this bar alone.
  @MainActor
  var belowThePhoto: XCUIElement {
    descendants(matching: .any).matching(identifier: "Below the Photo").firstMatch
  }

  /// The Original that the full-screen view shows, once it has loaded: of
  /// the Originals of the pages a swipe leads to, the one on the screen. The
  /// pages beside the screen stay, and XCTest cannot tell whether an
  /// Original there is hittable, so it asks only of the one on the screen.
  @MainActor
  var shownOriginal: XCUIElement? {
    images.matching(identifier: "Original").allElementsBoundByIndex.first {
      frame.contains($0.frame) && $0.isHittable
    }
  }

  /// The frames of the Originals that the full-screen view shows at least in
  /// part on the screen: one, whole, once a swipe has ended; two, each in
  /// part, where it ended between two Photos.
  @MainActor
  var framesOfTheOriginalsOnTheScreen: [CGRect] {
    images.matching(identifier: "Original").allElementsBoundByIndex.map(\.frame).filter {
      let onTheScreen = $0.intersection(frame)
      return !onTheScreen.isNull && onTheScreen.width > 1 && onTheScreen.height > 1
    }
  }

  /// Asserts that the full-screen view shows one Original alone on the
  /// screen, in its middle, once it has loaded: where a swipe ended between
  /// two Photos, it shows the two, each in part, and neither in the middle.
  @MainActor
  func assertOneOriginalShowsWhole(file: StaticString = #filePath, line: UInt = #line) {
    let middle = frame.midX
    let whole = XCTNSPredicateExpectation(
      predicate: NSPredicate { app, _ in
        guard let frames = (app as? XCUIApplication)?.framesOfTheOriginalsOnTheScreen else {
          return false
        }
        return frames.count == 1 && abs(frames[0].midX - middle) < 1
      }, object: self)
    XCTAssertEqual(
      XCTWaiter.wait(for: [whole], timeout: 10), .completed,
      "not one Original alone in the middle of the screen: \(framesOfTheOriginalsOnTheScreen)",
      file: file, line: line)
  }

  /// Opens the Photo at the position given, newest first from 0, of the Photo
  /// Group screen's grid full-screen, with a tap on its thumbnail.
  @MainActor
  func openFullScreen(photo index: Int, file: StaticString = #filePath, line: UInt = #line) {
    let thumbnail = gridPhotos.element(boundBy: index).thumbnails.firstMatch
    XCTAssertTrue(thumbnail.waitForExistence(timeout: 10), file: file, line: line)
    thumbnail.tap()
  }

  /// Asserts that the full-screen view shows the Photo at the position given,
  /// newest first from 0, of a Photo Group of `count` Photos: its dots say
  /// which, its title says when the Photo was taken, as `taken` gives it, as
  /// the full-screen view writes it: "Jun 1, 2026 at 11:00 AM" in the United
  /// States, beneath it its resolution, and, `withItsOriginal`, its Original
  /// shows, once it has loaded, which takes the Stand-ins five seconds
  /// (`Fixture.originalPace`).
  @MainActor
  func assertFullScreenShows(
    photo index: Int, of count: Int, taken: Date, resolution: String,
    withItsOriginal: Bool = true, file: StaticString = #filePath, line: UInt = #line
  ) {
    let page = "page \(index + 1) of \(count)"
    let turned = XCTNSPredicateExpectation(
      predicate: NSPredicate(format: "value == %@", page), object: pageIndicator)
    _ = XCTWaiter.wait(for: [turned], timeout: 10)
    XCTAssertEqual(pageIndicator.value as? String, page, file: file, line: line)
    let title = navigationBars[taken.formatted(date: .abbreviated, time: .shortened)]
    XCTAssertTrue(
      title.waitForExistence(timeout: 10), "no title of when the Photo was taken", file: file,
      line: line)
    XCTAssertTrue(
      title.staticTexts[resolution].exists, "no resolution \(resolution)", file: file, line: line)
    guard withItsOriginal else { return }
    let loaded = XCTNSPredicateExpectation(
      predicate: NSPredicate { app, _ in (app as? XCUIApplication)?.shownOriginal != nil },
      object: self)
    XCTAssertEqual(
      XCTWaiter.wait(for: [loaded], timeout: 30), .completed, "no Original shows", file: file,
      line: line)
  }

  /// Closes the full-screen view, and waits until the Photo Group screen of
  /// `photos` Photos shows again.
  @MainActor
  func closeTheFullScreenView(photos: Int, file: StaticString = #filePath, line: UInt = #line) {
    buttons["Close"].tap()
    assertThePhotoGroupScreenShows(photos: photos, file: file, line: line)
  }
}

/// When the Photos of the copies-far-apart Fixture's Photo Group were taken,
/// newest first, and their resolutions: the copy saved a year after the
/// second Photo, the copy saved three months after it, and the second Photo,
/// taken on 1 June 2026 at 11:00 UTC.
private let copies = [
  (taken: Date(timeIntervalSince1970: 1_811_847_600), resolution: "400 × 300"),
  (taken: Date(timeIntervalSince1970: 1_788_087_600), resolution: "1600 × 1200"),
  (taken: Date(timeIntervalSince1970: 1_780_311_600), resolution: "4032 × 3024"),
]

extension XCTestCase {
  /// Asserts that the full-screen view shows the Photo of the copies-far-apart
  /// Fixture's Photo Group at the position given, newest first from 0, and,
  /// `withItsOriginal`, its Original.
  @MainActor
  func assertFullScreenShowsTheCopies(
    photo index: Int, withItsOriginal: Bool = true, in app: XCUIApplication,
    file: StaticString = #filePath, line: UInt = #line
  ) {
    let photo = copies[index]
    app.assertFullScreenShows(
      photo: index, of: copies.count, taken: photo.taken, resolution: photo.resolution,
      withItsOriginal: withItsOriginal, file: file, line: line)
  }
}
