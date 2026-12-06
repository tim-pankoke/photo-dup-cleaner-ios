import XCTest

// What the UI tests find on the tabs' lists, on the Photo Group screen and
// on the Settings screen, how they scroll to it, the Scan they start, and
// cancel, whether one ran since the launch, how they open, pull up and close
// the Settings, open Advanced, ask to reset the settings and answer, and
// move the sliders, the points on the screen they tap and drag to, and how
// they leave the app: the Photo Groups the tab selected lists, which the
// tests on the Stand-ins count and open, and what the Similar Photos tab
// shows of a Scan and of the library check, which those tests and the tests
// on the simulator's own library share. The tab bar's are in
// TabQueries.swift, the full-screen view's in FullScreenViewQueries.swift,
// and Keep's in KeepQueries.swift.

extension XCUIApplication {
  /// The Photo Groups the tab selected lists, in their order.
  @MainActor
  var photoGroups: XCUIElementQuery {
    descendants(matching: .any).matching(identifier: "Photo Group")
  }

  /// The Photo Group of the list of the tab selected whose row shows the
  /// day given, as the list writes a day (`assertPhotoGroup(_:photos:newest:)`):
  /// in a list longer than the screen, one each of whose rows shows another
  /// day, the row the User looks for as they scroll. It exists only where
  /// the list has laid its row out, on the screen or close to it.
  @MainActor
  func photoGroup(ofTheDay newest: Date) -> XCUIElement {
    photoGroups.containing(
      NSPredicate(
        format: "identifier == %@ AND label == %@", "Date",
        newest.formatted(date: .abbreviated, time: .omitted))
    ).firstMatch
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

  /// Asserts that the Photo Group screen of that many Photos says nothing of
  /// how many Photo Groups its tab lists (spec 0004): its navigation bar
  /// holds no text of groups, under its title or anywhere else.
  @MainActor
  func assertThePhotoGroupScreenSaysNoNumberOfPhotoGroups(
    photos: Int, file: StaticString = #filePath, line: UInt = #line
  ) {
    let bar = navigationBars["\(photos) photos"]
    XCTAssertTrue(
      bar.waitForExistence(timeout: 10), "no Photo Group screen of \(photos) photos", file: file,
      line: line)
    let number = bar.staticText(matching: ".*group.*")
    XCTAssertFalse(
      number.exists, "the Photo Group screen says “\(number.label)”", file: file, line: line)
  }

  /// Taps the Photo Group at the position given in the list of the tab
  /// selected, from 0, once it shows, and waits until its screen shows its
  /// Photos, as many as given. The Similar Photos tab lists the Photo Groups
  /// to review, in the order chosen in its menu "Sort By", newest first
  /// until the User chooses Most Photos, and the Reviewed tab those reviewed,
  /// newest first.
  @MainActor
  func openPhotoGroup(
    _ index: Int, photos: Int, file: StaticString = #filePath, line: UInt = #line
  ) {
    let photoGroup = photoGroups.element(boundBy: index)
    XCTAssertTrue(photoGroup.waitForExistence(timeout: 10), file: file, line: line)
    photoGroup.tap()
    assertThePhotoGroupScreenShows(photos: photos, file: file, line: line)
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
    staticTexts[Self.lookingThroughThePhotosWords]
  }

  /// The row of the Similar Photos tab's list that holds the headline of a
  /// running Scan, and below it its progress.
  @MainActor
  var lookingThroughThePhotosRow: XCUIElement {
    row(saying: Self.lookingThroughThePhotosWords)
  }

  /// The words of `lookingThroughThePhotos`, which its row holds too.
  private static let lookingThroughThePhotosWords = "Looking through your photos…"

  /// Asserts that the running Scan, before it has read the library, shows its
  /// spinner, spinning, below its headline, in their row
  /// (`assertItsSpinnerSpins(beside:)`), where its bar and its counts show
  /// once it has.
  @MainActor
  func assertTheScanShowsItsSpinner(file: StaticString = #filePath, line: UInt = #line) {
    let headline = lookingThroughThePhotos
    let spinner = lookingThroughThePhotosRow.assertItsSpinnerSpins(
      beside: headline, file: file, line: line)
    XCTAssertGreaterThanOrEqual(
      spinner.frame.minY, headline.frame.maxY,
      "the spinner at \(spinner.frame) is not below the headline at \(headline.frame)", file: file,
      line: line)
  }

  /// The headline of a Scan the User cancelled, until the next one starts.
  @MainActor
  var cancelled: XCUIElement {
    staticTexts["Cancelled"]
  }

  /// The title of the start screen's empty state, before the first complete
  /// Scan, once the app has checked the library.
  @MainActor
  var noSimilarPhotosYet: XCUIElement {
    staticTexts["No Similar Photos Yet"]
  }

  /// What the start screen says once the last Scan was complete and found
  /// no Photo Group, while it does not check the library.
  @MainActor
  var noSimilarPhotosFound: XCUIElement {
    staticTexts["No similar photos found"]
  }

  /// What the start screen says while the app checks the library, at launch
  /// and on each return to the foreground.
  @MainActor
  var checkingForChanges: XCUIElement {
    staticTexts[Self.checkingForChangesWords]
  }

  /// The row of the Similar Photos tab's list that says "Checking for
  /// changes…".
  @MainActor
  var checkingForChangesRow: XCUIElement {
    row(saying: Self.checkingForChangesWords)
  }

  /// The words of `checkingForChanges`, which its row holds too.
  private static let checkingForChangesWords = "Checking for changes…"

  /// The row of the list of the tab selected that holds a text of the words
  /// given.
  @MainActor
  private func row(saying words: String) -> XCUIElement {
    cells.containing(.staticText, identifier: words).firstMatch
  }

  /// Asserts that "Checking for changes…" shows its spinner, spinning,
  /// beside the words (`assertItsSpinnerSpins(beside:)`): in their row,
  /// before them, on their line.
  @MainActor
  func assertCheckingForChangesShowsItsSpinner(
    file: StaticString = #filePath, line: UInt = #line
  ) {
    let words = checkingForChanges
    let spinner = checkingForChangesRow.assertItsSpinnerSpins(
      beside: words, file: file, line: line)
    XCTAssertLessThanOrEqual(
      spinner.frame.maxX, words.frame.minX, "the spinner is not before the words", file: file,
      line: line)
    XCTAssertTrue(
      (words.frame.minY...words.frame.maxY).contains(spinner.frame.midY),
      "the spinner at \(spinner.frame) is not on the line of the words at \(words.frame)",
      file: file, line: line)
  }

  /// The title of the screen under denied or restricted Access.
  @MainActor
  var noAccessToPhotos: XCUIElement {
    staticTexts["No Access to Photos"]
  }

  /// The button that leads from the Photo Group screen back to the list of
  /// the Similar Photos tab.
  @MainActor
  var backToSimilarPhotos: XCUIElement {
    navigationBars.buttons[PhotoGroupsTab.similarPhotos.rawValue]
  }

  /// The button that leads from the Photo Group screen back to the list of
  /// the Reviewed tab.
  @MainActor
  var backToReviewed: XCUIElement {
    navigationBars.buttons[PhotoGroupsTab.reviewed.rawValue]
  }

  /// Taps Find Similar Photos, once the button shows, within the time given.
  @MainActor
  func startAScan(
    within timeout: TimeInterval = 10, file: StaticString = #filePath, line: UInt = #line
  ) {
    XCTAssertTrue(
      findSimilarPhotos.waitForExistence(timeout: timeout), "no button that starts a Scan",
      file: file, line: line)
    findSimilarPhotos.tap()
  }

  /// Starts a Scan, which the Stand-ins hold once it is done with the first
  /// `analyzed` Photos of the Fixture of that many (`holdTheScan(after:)`),
  /// and waits until it says it checked them: for up to `timeout` for the
  /// button that starts it, and as long again for its count.
  @MainActor
  func startAHeldScan(
    heldAfter analyzed: Int, of photos: Int, within timeout: TimeInterval = 30,
    file: StaticString = #filePath, line: UInt = #line
  ) {
    startAScan(within: timeout, file: file, line: line)
    XCTAssertTrue(
      photosChecked("\(analyzed)", of: photos).waitForExistence(timeout: timeout), file: file,
      line: line)
  }

  /// Starts a Scan that the Stand-ins hold, as `startAHeldScan(heldAfter:of:)`
  /// does, and cancels it, as the User does with its Cancel button, until the
  /// screen says "Cancelled".
  @MainActor
  func startAScanAndCancelIt(
    heldAfter analyzed: Int, of photos: Int, file: StaticString = #filePath, line: UInt = #line
  ) {
    startAHeldScan(heldAfter: analyzed, of: photos, file: file, line: line)
    buttons["Cancel"].tap()
    XCTAssertTrue(cancelled.waitForExistence(timeout: 10), file: file, line: line)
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

  /// Waits until the app has checked the library, with the Check that
  /// follows a complete Scan, so that the screen shows what they found, and
  /// asserts that no Scan has run since the app launched, on the Fixture of
  /// that many Photos: the button that starts one shows, and neither a
  /// running Scan nor a Scan's count.
  @MainActor
  func assertNoScanRanSinceTheLaunch(
    of photos: Int, file: StaticString = #filePath, line: UInt = #line
  ) {
    XCTAssertTrue(
      checkingForChanges.waitForNonExistence(timeout: 30), "the app still checks the library",
      file: file, line: line)
    XCTAssertTrue(
      findSimilarPhotos.exists, "no button that starts a Scan", file: file, line: line)
    XCTAssertFalse(lookingThroughThePhotos.exists, "a Scan runs", file: file, line: line)
    XCTAssertFalse(
      photosChecked("[0-9]+", of: photos).exists, "a Scan ran", file: file, line: line)
  }

  /// The Settings screen's slider "How similar", from stricter at its left
  /// to looser at its right: the similarity threshold.
  @MainActor
  var howSimilar: XCUIElement {
    sliders["How similar"]
  }

  /// The Settings screen's bar, which holds its title and its Done button.
  @MainActor
  var settingsBar: XCUIElement {
    navigationBars["Settings"]
  }

  /// The bar of Advanced, which the Settings open: its title, the button
  /// back to the Settings, and the Done button.
  @MainActor
  var advancedBar: XCUIElement {
    navigationBars["Advanced"]
  }

  /// The button that closes the Settings, on their bar or on Advanced's: a
  /// Done in a bar, apart from the Photo Group screen's Done below its
  /// Photos, which reviews it (`done`).
  @MainActor
  var doneOnTheSettings: XCUIElement {
    navigationBars.buttons["Done"]
  }

  /// The button at the end of the Settings that resets every setting, once
  /// the User has answered its question.
  @MainActor
  var resetToDefaults: XCUIElement {
    buttons["Reset to Defaults"]
  }

  /// The question that "Reset to Defaults" asks before it resets.
  @MainActor
  var questionToReset: XCUIElement {
    alerts["Reset to Defaults?"]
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

  /// Whether the element given exists, can be tapped and lies wholly within
  /// its frame: XCTest found the switch at the end of spec 0001's settings,
  /// pulled up to the whole screen, hittable while it lay past the screen's
  /// bottom edge, where a tap missed it. A row of a list far past the
  /// screen's edge does not exist.
  @MainActor
  func showsWhole(_ element: XCUIElement) -> Bool {
    element.exists && element.isHittable && frame.contains(element.frame)
  }

  /// Asserts that the row shows a spinner, spinning, beside the words given,
  /// which it holds, and returns the spinner, so that the caller asserts
  /// where it lies.
  ///
  /// XCTest gives a spinner the value "1" while it spins and "0" while it
  /// stands still. One standing still is invisible, and leaves an empty gap
  /// beside the words, as the spinners of the Similar Photos tab's list did
  /// once the list had scrolled their row off the screen and back (`Spinner`).
  @MainActor
  func assertItsSpinnerSpins(
    beside words: XCUIElement, file: StaticString = #filePath, line: UInt = #line
  ) -> XCUIElement {
    let spinner = activityIndicators.firstMatch
    XCTAssertTrue(spinner.exists, "no spinner beside “\(words.label)”", file: file, line: line)
    XCTAssertEqual(
      spinner.value as? String, "1", "the spinner beside “\(words.label)” stands still",
      file: file, line: line)
    return spinner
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

  /// The first text inside the element whose whole label the regular
  /// expression matches: on a screen of the app, in a row of it, or in iOS's
  /// alert.
  @MainActor
  func staticText(matching pattern: String) -> XCUIElement {
    staticTexts.matching(NSPredicate(format: "label MATCHES %@", pattern)).firstMatch
  }

  /// Drags the slider's thumb to the normalized position given, where it
  /// shows another value than it shows now, until its value has changed.
  /// XCUITest's drag on a slider of the Settings now and then moves the
  /// Settings in place of the thumb: they stretch under the finger, and the
  /// slider keeps its value, as spec 0001's Similar threshold kept 0.500 on
  /// one run of `make e2e` and moved on the next. So it drags again where the
  /// value stayed, as the User would, and fails after three drags.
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
  /// before letting go, as the User drags the Settings or their content to
  /// where it is to stay: let go at once, it would fling on by a distance of
  /// its own.
  @MainActor
  func dragAndHold(to point: XCUICoordinate) {
    coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).press(
      forDuration: 0.1, thenDragTo: point, withVelocity: .slow, thenHoldForDuration: 0.3)
  }
}

extension XCTestCase {
  /// Taps the Settings button in the navigation bar of the tab given,
  /// Similar Photos unless another is, on its list, and waits until the
  /// Settings show, over half the screen.
  @MainActor
  func openTheSettings(
    in app: XCUIApplication, on tab: PhotoGroupsTab = .similarPhotos,
    file: StaticString = #filePath, line: UInt = #line
  ) {
    let button = app.navigationBar(of: tab).buttons["Settings"]
    XCTAssertTrue(button.waitForExistence(timeout: 10), file: file, line: line)
    button.tap()
    XCTAssertTrue(app.settingsBar.waitForExistence(timeout: 10), file: file, line: line)
    XCTAssertTrue(app.howSimilar.waitForExistence(timeout: 10), file: file, line: line)
  }

  /// Pulls the Settings up from half the screen to the whole of it, as the
  /// User does to see more of them, so that a swipe on the screen scrolls
  /// them: it drags their bar, the Settings' or that of Advanced, to the top
  /// of the screen and holds it there. A swipe on the bar flicks it up by its
  /// own height alone, some 40 points, and the Settings took that for a pull
  /// now and then only, on CI's runner not even in three swipes.
  @MainActor
  func pullUpTheSettings(
    in app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line
  ) {
    // The list's bar lies behind the Settings.
    let bar = app.advancedBar.exists ? app.advancedBar : app.settingsBar

    bar.dragAndHold(to: app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.1)))

    XCTAssertLessThan(
      bar.frame.minY, app.frame.height / 4, "the Settings are not pulled up", file: file,
      line: line)
  }

  /// Taps Advanced on the Settings, pulled up to the whole screen, and waits
  /// until Advanced shows.
  @MainActor
  func openAdvanced(
    in app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line
  ) {
    pullUpTheSettings(in: app, file: file, line: line)
    let advanced = app.buttons["Advanced"]
    app.scrollDown(to: advanced, file: file, line: line)
    advanced.tap()
    XCTAssertTrue(app.advancedBar.waitForExistence(timeout: 10), file: file, line: line)
  }

  /// Taps "Reset to Defaults" at the end of the Settings, pulled up to the
  /// whole screen, and waits until the question whether to reset shows.
  @MainActor
  func askToReset(
    in app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line
  ) {
    pullUpTheSettings(in: app, file: file, line: line)
    app.scrollDown(to: app.resetToDefaults, file: file, line: line)
    app.resetToDefaults.tap()
    XCTAssertTrue(
      app.questionToReset.waitForExistence(timeout: 10), "no question", file: file, line: line)
  }

  /// Answers the question whether to reset with the button named, and waits
  /// until it is gone.
  @MainActor
  func answerTheQuestionToReset(
    _ answer: String, in app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line
  ) {
    app.questionToReset.buttons[answer].tap()
    XCTAssertTrue(
      app.questionToReset.waitForNonExistence(timeout: 10), file: file, line: line)
  }

  /// Taps Done on the Settings, or on Advanced, and waits until the Settings
  /// are gone from over the list of the tab given, Similar Photos unless
  /// another is.
  @MainActor
  func closeTheSettings(
    in app: XCUIApplication, on tab: PhotoGroupsTab = .similarPhotos,
    file: StaticString = #filePath, line: UInt = #line
  ) {
    app.doneOnTheSettings.tap()
    XCTAssertTrue(
      app.navigationBar(of: tab).buttons["Settings"].waitForExistence(timeout: 10), file: file,
      line: line)
    XCTAssertTrue(app.settingsBar.waitForNonExistence(timeout: 10), file: file, line: line)
    XCTAssertTrue(app.advancedBar.waitForNonExistence(timeout: 10), file: file, line: line)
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
    waitUntilItLeftTheForeground(app)
  }

  /// Brings the Settings app to the front, as the User does to use another
  /// app meanwhile, and waits until XCTest knows that the app has left the
  /// foreground, as `sendToTheBackground(_:)` does.
  @MainActor
  func bringAnotherAppToTheFront(over app: XCUIApplication) {
    XCUIApplication(bundleIdentifier: "com.apple.Preferences").activate()
    waitUntilItLeftTheForeground(app)
  }

  /// Waits until XCTest knows that the app has left the foreground, for up
  /// to a minute (`sendToTheBackground(_:)`).
  @MainActor
  private func waitUntilItLeftTheForeground(_ app: XCUIApplication) {
    let left = expectation(
      for: NSPredicate(format: "state != %d", XCUIApplication.State.runningForeground.rawValue),
      evaluatedWith: app)
    wait(for: [left], timeout: 60)
  }

  /// How many Photos of the library of that many the Scan shows as checked
  /// so far, once it shows its count, within the time given: a running Scan
  /// shows none until it has read the store and the library, and grouped the
  /// Photos again.
  @MainActor
  func photosChecked(
    in app: XCUIApplication, of photos: Int, within timeout: TimeInterval = 30,
    file: StaticString = #filePath, line: UInt = #line
  ) throws -> Int {
    let count = app.photosChecked("[0-9]+", of: photos)
    XCTAssertTrue(
      count.waitForExistence(timeout: timeout), "the Scan shows no count", file: file, line: line)
    return try XCTUnwrap(leadingNumber(of: count.label), file: file, line: line)
  }
}

/// The number a label starts with, such as 42 of "42 of 100 photos checked",
/// or of a bar's value, "33%".
func leadingNumber(of label: String) -> Int? {
  Int(label.prefix { $0.isNumber })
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
  XCTAssertTrue(photo.keepToggle.exists, "no Keep checkmark", file: file, line: line)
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
