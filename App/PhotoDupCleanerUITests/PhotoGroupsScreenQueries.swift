import XCTest

// What the UI tests find on the Photo Groups screen, on the Photo Group
// screen, in the full-screen view and on the Calibration panel, how they
// scroll to it, the Scan they start, whether one ran since the launch, how
// they open and close the full-screen view, how they open, pull up and close
// the Calibration panel and move its sliders, the points on the screen they
// tap and drag to, the alerts that say why a Photo stays, and how they leave
// the app: the Photo Groups the list shows, which the tests on the
// Stand-ins count and open, and what it shows of a Scan, which those tests
// and the tests on the simulator's own library share.

extension XCUIApplication {
  /// The Photo Groups the screen lists, in their order.
  @MainActor
  var photoGroups: XCUIElementQuery {
    descendants(matching: .any).matching(identifier: "Photo Group")
  }

  /// The grid of the Photo Group screen's Photos.
  @MainActor
  var grid: XCUIElement {
    descendants(matching: .any).matching(identifier: "Grid").firstMatch
  }

  /// The Photos of the Photo Group screen's grid, newest first.
  @MainActor
  var gridPhotos: XCUIElementQuery {
    grid.descendants(matching: .any).matching(identifier: "Grid Photo")
  }

  /// Waits until the Photo Group screen shows that many Photos: in its title,
  /// as "3 photos", and as thumbnails in its grid.
  @MainActor
  func assertThePhotoGroupScreenShows(
    photos: Int, file: StaticString = #filePath, line: UInt = #line
  ) {
    XCTAssertTrue(
      navigationBars["\(photos) photos"].waitForExistence(timeout: 10),
      "no Photo Group screen of \(photos) photos", file: file, line: line)
    assertThumbnails(photos, in: grid, file: file, line: line)
    XCTAssertEqual(gridPhotos.count, photos, file: file, line: line)
  }

  /// The count of a Scan, running or not, "n of m photos checked", where
  /// `checked` is a regular expression that matches n, such as "12". The Scan
  /// of the thousands Fixture groups its digits, as "3,000 of 8,000", so its
  /// test finds its count itself.
  @MainActor
  func photosChecked(_ checked: String, of photos: Int) -> XCUIElement {
    staticText(matching: "\(checked) of \(photos) photos checked")
  }

  /// How many Photos a Scan, running or not, could not analyze, such as "2
  /// photos could not be checked", where `photos` is a regular expression
  /// that matches "2 photos".
  @MainActor
  func notChecked(matching photos: String) -> XCUIElement {
    staticText(matching: "\(photos) could not be checked")
  }

  /// The button that starts a Scan, which shows while none runs.
  @MainActor
  var findSimilarPhotos: XCUIElement {
    buttons["Find Similar Photos"]
  }

  /// The headline of a running Scan, which shows while one runs.
  @MainActor
  var lookingThroughThePhotos: XCUIElement {
    staticTexts["Looking through your photos…"]
  }

  /// The headline of a Scan the User cancelled, until the next one starts.
  @MainActor
  var cancelled: XCUIElement {
    staticTexts["Cancelled"]
  }

  /// The title of the start screen's empty state, before the first Scan.
  @MainActor
  var noSimilarPhotosYet: XCUIElement {
    staticTexts["No Similar Photos Yet"]
  }

  /// The title of the screen under denied or restricted Access.
  @MainActor
  var noAccessToPhotos: XCUIElement {
    staticTexts["No Access to Photos"]
  }

  /// The button that leads from the Photo Group screen back to the list.
  @MainActor
  var backToSimilarPhotos: XCUIElement {
    navigationBars.buttons["Similar Photos"]
  }

  /// Taps Find Similar Photos, once the button shows.
  @MainActor
  func startAScan(file: StaticString = #filePath, line: UInt = #line) {
    XCTAssertTrue(
      findSimilarPhotos.waitForExistence(timeout: 10), "no button that starts a Scan", file: file,
      line: line)
    findSimilarPhotos.tap()
  }

  /// Starts a Scan, and waits until the Scan of the Fixture of that many
  /// Photos, each of which it can analyze, is complete.
  @MainActor
  func scanUntilItIsComplete(photos: Int, file: StaticString = #filePath, line: UInt = #line) {
    startAScan(file: file, line: line)
    assertTheScanEnds(analyzing: photos, of: photos, file: file, line: line)
  }

  /// Waits until the Scan under way, or one that has just ended, shows that
  /// it analyzed that many of the library's Photos, and the button that starts
  /// the next: a running Scan shows its count too, and no button, as while
  /// it groups the Photos, done with each of them.
  @MainActor
  func assertTheScanEnds(
    analyzing analyzed: Int, of photos: Int, file: StaticString = #filePath, line: UInt = #line
  ) {
    XCTAssertTrue(
      photosChecked("\(analyzed)", of: photos).waitForExistence(timeout: 60), file: file, line: line
    )
    XCTAssertTrue(findSimilarPhotos.waitForExistence(timeout: 30), file: file, line: line)
  }

  /// Asserts that no Scan has run since the app launched, on the Fixture of
  /// that many Photos: the button that starts one shows, and neither a
  /// running Scan nor a Scan's count.
  @MainActor
  func assertNoScanRanSinceTheLaunch(
    of photos: Int, file: StaticString = #filePath, line: UInt = #line
  ) {
    XCTAssertTrue(
      findSimilarPhotos.exists, "no button that starts a Scan", file: file, line: line)
    XCTAssertFalse(lookingThroughThePhotos.exists, "a Scan runs", file: file, line: line)
    XCTAssertFalse(
      photosChecked("[0-9]+", of: photos).exists, "a Scan ran", file: file, line: line)
  }

  /// The Calibration panel's slider of the similarity threshold.
  @MainActor
  var similarityThreshold: XCUIElement {
    sliders["Similarity threshold"]
  }

  /// The Calibration panel's bar, which holds its title and its Done button.
  @MainActor
  var calibrationPanelBar: XCUIElement {
    navigationBars["Calibration"]
  }

  /// The dots below the Photo in the full-screen view, which show which of its
  /// Photo Group's Photos it shows, and read as "page 2 of 3".
  @MainActor
  var pageIndicator: XCUIElement {
    pageIndicators.firstMatch
  }

  /// The bar below the Photo in the full-screen view, which holds its Keep
  /// button (`keepCheckmark`) and the heart of a favorite. The Photo Group
  /// screen, which the full-screen view covers, stays among the elements
  /// XCTest finds, with a Keep checkmark on each Photo, so a query for the
  /// full-screen view's looks in this bar alone.
  @MainActor
  var belowThePhoto: XCUIElement {
    descendants(matching: .any).matching(identifier: "Below the Photo").firstMatch
  }

  /// The Original that the full-screen view shows, once it has loaded: of
  /// the Originals of the pages a swipe leads to, the one on the screen.
  @MainActor
  var shownOriginal: XCUIElement? {
    images.matching(identifier: "Original").allElementsBoundByIndex.first {
      $0.isHittable && frame.contains($0.frame)
    }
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
  /// States, beneath it its resolution, and its Original shows, once it has
  /// loaded, which takes the Stand-ins five seconds (`Fixture.originalPace`).
  @MainActor
  func assertFullScreenShows(
    photo index: Int, of count: Int, taken: Date, resolution: String,
    file: StaticString = #filePath, line: UInt = #line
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

  /// The point on the screen at the distances given from its top left
  /// corner, in points, as an element's frame gives them.
  @MainActor
  func point(x: CGFloat, y: CGFloat) -> XCUICoordinate {
    coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: x, dy: y))
  }
}

extension XCUIElement {
  /// Swipes up on it until the element given is wholly on it, up to ten
  /// times, as the User scrolls down to see it.
  @MainActor
  func scrollDown(to element: XCUIElement, file: StaticString = #filePath, line: UInt = #line) {
    for _ in 0..<10 where !showsWhole(element) { swipeUp() }
    XCTAssertTrue(showsWhole(element), file: file, line: line)
  }

  /// Swipes down on it until the element given is wholly on it, up to ten
  /// times, as the User scrolls up to see it.
  @MainActor
  func scrollUp(to element: XCUIElement, file: StaticString = #filePath, line: UInt = #line) {
    for _ in 0..<10 where !showsWhole(element) { swipeDown() }
    XCTAssertTrue(showsWhole(element), file: file, line: line)
  }

  /// Whether the element given can be tapped and lies wholly within its
  /// frame: XCTest found the switch at the end of the Calibration panel
  /// pulled up hittable while it lay past the screen's bottom edge, where a
  /// tap missed it.
  @MainActor
  private func showsWhole(_ element: XCUIElement) -> Bool {
    element.isHittable && frame.contains(element.frame)
  }

  /// The mark that a Photo Group changed since the User's Decision, in its
  /// row of the list or on its screen.
  @MainActor
  var changedSinceTheDecision: XCUIElement {
    staticTexts["Changed since your choice"]
  }

  /// The thumbnails of Photos it shows, as far as they have loaded.
  @MainActor
  var thumbnails: XCUIElementQuery {
    images.matching(identifier: "Thumbnail")
  }

  /// The Keep marks it shows of the Photos that stay, each of which reads
  /// "Keep" and is selected: in a row of the list, the checkmark on the
  /// thumbnail of each Keeper; on the Photo Group screen, the Keep checkmark
  /// of each Keeper; in the full-screen view, its Keep button while the
  /// Photo it shows stays.
  @MainActor
  var keepMarks: XCUIElementQuery {
    descendants(matching: .any).matching(
      NSPredicate(format: "identifier == 'Keep' AND selected == YES"))
  }

  /// The Keep checkmark of the Photo of the Photo Group screen's grid, which
  /// shows whether the Photo stays and toggles it; or the full-screen view's
  /// Keep button, which does the same for the Photo it shows.
  @MainActor
  var keepCheckmark: XCUIElement {
    buttons.matching(identifier: "Keep").firstMatch
  }

  /// The first text inside the element whose whole label the regular
  /// expression matches: on a screen of the app, in a row of it, or in iOS's
  /// alert.
  @MainActor
  func staticText(matching pattern: String) -> XCUIElement {
    staticTexts.matching(NSPredicate(format: "label MATCHES %@", pattern)).firstMatch
  }

  /// Drags the slider's thumb to the normalized position given, where it
  /// shows another value than it shows now, until its value has changed.
  /// XCUITest's drag on a slider of the Calibration panel now and then moves
  /// the panel in place of the thumb: the panel stretches under the finger,
  /// and the slider keeps its value, as spec 0001's Similar threshold kept
  /// 0.500 on one run of `make e2e` and moved on the next. So it drags again
  /// where the value stayed, as the User would, and fails after three drags.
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

  /// Drags the element by its middle to the point given, and holds it there
  /// before letting go, as the User drags the panel or its content to where
  /// it is to stay: let go at once, it would fling on by a distance of its
  /// own.
  @MainActor
  func dragAndHold(to point: XCUICoordinate) {
    coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).press(
      forDuration: 0.1, thenDragTo: point, withVelocity: .slow, thenHoldForDuration: 0.3)
  }
}

extension XCTestCase {
  /// Taps the Calibration button on the Photo Groups screen, and waits until
  /// the panel shows.
  @MainActor
  func openTheCalibrationPanel(
    in app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line
  ) {
    let button = app.buttons["Calibration"]
    XCTAssertTrue(button.waitForExistence(timeout: 10), file: file, line: line)
    button.tap()
    XCTAssertTrue(app.calibrationPanelBar.waitForExistence(timeout: 10), file: file, line: line)
    XCTAssertTrue(
      app.similarityThreshold.waitForExistence(timeout: 10), file: file, line: line)
  }

  /// Pulls the panel up from half the screen to the whole of it, as the User
  /// does to see more of it, so that a swipe on the screen scrolls the panel:
  /// it drags the panel's bar to the top of the screen and holds it there.
  /// A swipe on the bar flicks it up by its own height alone, some 40
  /// points, and the panel took that for a pull now and then only, on CI's
  /// runner not even in three swipes.
  @MainActor
  func pullUpThePanel(
    in app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line
  ) {
    let bar = app.calibrationPanelBar

    bar.dragAndHold(to: app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.1)))

    XCTAssertLessThan(
      bar.frame.minY, app.frame.height / 4, "the panel is not pulled up", file: file, line: line)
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

/// Asserts that the Photo Group in the list shows its number of Photos, as
/// "3 photos", as many thumbnails, and a Keep mark that reads "Keep" on at
/// least one of them, and that its number of Photos and its Keep marks lie
/// whole within its row. A row laid out wider than the list pushes them past
/// the row's edges, where they are cut off, though they are there to count
/// all the same. The thumbnails are left out of that check: those that do not
/// fit are cut off at the row's edge (`PhotoGroupRow`).
///
/// Where `newest` is given, it asserts as well that the row shows the day
/// that Photo was taken, its newest, as the list writes a day: "Jun 1,
/// 2026" in the United States.
@MainActor
func assertPhotoGroup(
  _ photoGroup: XCUIElement, photos: Int, newest: Date? = nil, file: StaticString = #filePath,
  line: UInt = #line
) {
  let number = photoGroup.staticTexts["\(photos) photos"]
  XCTAssertTrue(number.exists, "no \(photos) photos", file: file, line: line)
  assertThumbnails(photos, in: photoGroup, file: file, line: line)
  let marks = photoGroup.keepMarks.allElementsBoundByIndex
  XCTAssertFalse(marks.isEmpty, "no Keep mark", file: file, line: line)
  for mark in marks {
    XCTAssertEqual(mark.label, "Keep", file: file, line: line)
  }
  var shown = [number] + marks
  if let newest {
    let date = photoGroup.staticTexts["Date"]
    XCTAssertEqual(
      date.label, newest.formatted(date: .abbreviated, time: .omitted), "its date", file: file,
      line: line)
    shown.append(date)
  }
  for element in shown where element.exists {
    XCTAssertTrue(
      photoGroup.frame.contains(element.frame),
      "\"\(element.label)\" at \(element.frame) is cut off by the edge of its row at "
        + "\(photoGroup.frame)",
      file: file, line: line)
  }
}

/// Asserts that the Photo of the Photo Group screen's grid shows its
/// thumbnail, its Keep checkmark, selected where it is a Keeper, the heart of
/// a favorite where `status` holds "Favorite", and "Edited" where it holds
/// that. Where `taken` is given, it asserts as well that the Photo shows when
/// it was taken, as the grid writes it: "Jun 1, 2026 at 11:00 AM" in the
/// United States; and where `resolution` is given, that it shows that, such
/// as "4032 × 3024".
@MainActor
func assertGridPhoto(
  _ photo: XCUIElement, isKeeper: Bool, status: Set<String>, taken: Date? = nil,
  resolution: String? = nil, file: StaticString = #filePath, line: UInt = #line
) {
  assertThumbnails(1, in: photo, file: file, line: line)
  XCTAssertTrue(photo.keepCheckmark.exists, "no Keep checkmark", file: file, line: line)
  XCTAssertEqual(
    photo.keepMarks.allElementsBoundByIndex.map(\.label), isKeeper ? ["Keep"] : [],
    "Keep marks", file: file, line: line)
  XCTAssertEqual(
    photo.images["Favorite"].exists, status.contains("Favorite"), "the heart of a favorite",
    file: file, line: line)
  XCTAssertEqual(
    photo.staticTexts["Edited"].exists, status.contains("Edited"), "Edited", file: file,
    line: line)
  if let taken {
    XCTAssertEqual(
      photo.staticTexts["Date"].label, taken.formatted(date: .abbreviated, time: .shortened),
      "when it was taken", file: file, line: line)
  }
  if let resolution {
    XCTAssertEqual(
      photo.staticTexts["Resolution"].label, resolution, "its resolution", file: file, line: line)
  }
}

/// Asserts that the Photo Group screen's grid shows `count` Photos, and the
/// Keep mark on those at the positions given, newest first from 0, and on no
/// other. A tap on a Keep checkmark toggles it in a task of its own, so it
/// waits until each Photo shows as many marks as it should, by their count
/// (`keepMarks`).
@MainActor
func assertKeepers(
  _ keepers: Set<Int>, of count: Int, in app: XCUIApplication, file: StaticString = #filePath,
  line: UInt = #line
) {
  XCTAssertTrue(
    app.gridPhotos.element(boundBy: count - 1).waitForExistence(timeout: 10), file: file,
    line: line)
  XCTAssertEqual(app.gridPhotos.count, count, file: file, line: line)
  for index in 0..<count {
    let marks = app.gridPhotos.element(boundBy: index).keepMarks
    let expected = keepers.contains(index) ? 1 : 0
    let counted = XCTNSPredicateExpectation(
      predicate: NSPredicate(format: "count == %d", expected), object: marks)
    _ = XCTWaiter.wait(for: [counted], timeout: 10)
    XCTAssertEqual(
      marks.count, expected, "Keep marks of Photo \(index + 1)", file: file, line: line)
  }
}

extension XCTestCase {
  /// Asserts that the app's alert titled as given shows, and says the
  /// message given, keeps a screenshot of it under the name given, and
  /// asserts that it is gone once the User taps OK: the alert that says why
  /// a Photo stays, on the Photo Group screen and in the full-screen view
  /// alike.
  @MainActor
  func assertTheAlert(
    _ title: String, says message: String, screenshot name: String, in app: XCUIApplication,
    file: StaticString = #filePath, line: UInt = #line
  ) {
    let alert = app.alerts[title]
    XCTAssertTrue(
      alert.waitForExistence(timeout: 10), "no alert “\(title)”", file: file, line: line)
    XCTAssertTrue(
      alert.staticTexts[message].exists, "the alert says otherwise", file: file, line: line)
    screenshot(name)
    alert.buttons["OK"].tap()
    XCTAssertTrue(alert.waitForNonExistence(timeout: 10), file: file, line: line)
  }

  /// Asserts that the alert that says why a favorite stays shows, keeps a
  /// screenshot of it under the name given, and closes it.
  @MainActor
  func assertTheFavoriteStays(
    screenshot name: String, in app: XCUIApplication, file: StaticString = #filePath,
    line: UInt = #line
  ) {
    assertTheAlert(
      "Favorites Are Always Kept",
      says:
        "This photo is a favorite. To stop keeping it, remove it from your favorites in Photos first.",
      screenshot: name, in: app, file: file, line: line)
  }

  /// Asserts that the alert that says why the last Keeper of a Photo Group
  /// stays shows, keeps a screenshot of it under the name given, and closes
  /// it.
  @MainActor
  func assertTheLastKeeperStays(
    screenshot name: String, in app: XCUIApplication, file: StaticString = #filePath,
    line: UInt = #line
  ) {
    assertTheAlert(
      "Keep at Least One Photo",
      says: "This is the only photo here marked Keep. Mark another one first.",
      screenshot: name, in: app, file: file, line: line)
  }
}
