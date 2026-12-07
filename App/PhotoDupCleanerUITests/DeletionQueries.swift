import XCTest

// What the UI tests find of the Deletion, and how they go through it: the
// Delete button pinned at the bottom of the Reviewed tab, the line under it
// while it waits, the Deletion's summary and its confirm button, the
// Stand-ins' question to delete, which takes the place of iOS's, and what
// the Deletion came to.

extension XCUIApplication {
  /// The Delete button pinned at the bottom of the Reviewed tab, which says
  /// how many Photos the Deletion deletes, such as "Delete 4 Photos".
  @MainActor
  var deleteButton: XCUIElement {
    buttons["Delete Button"]
  }

  /// The line under the Delete button while it waits for the Scan.
  @MainActor
  var deletingWaitsForTheScan: XCUIElement {
    staticTexts["Deleting waits until Photo Cleaner has looked through your photos."]
  }

  /// The line under the Delete button while it waits for the library check.
  @MainActor
  var deletingWaitsForTheCheck: XCUIElement {
    staticTexts["Deleting waits until Photo Cleaner has checked for changes."]
  }

  /// The summary's button that confirms the Deletion.
  @MainActor
  var confirmDeletion: XCUIElement {
    buttons["Confirm Deletion"]
  }

  /// The Stand-ins' question to delete Photos, in place of iOS's.
  @MainActor
  var standInsQuestionToDelete: XCUIElement {
    alerts.matching(NSPredicate(format: "label BEGINSWITH %@", "Stand-in: Allow")).firstMatch
  }

  /// What the Deletion came to, in its sheet.
  @MainActor
  var deletionResult: XCUIElement {
    otherElements["Deletion Result"]
  }

  /// The Celebration of a Deletion that deleted Photos, in what it came to:
  /// the burst, and the count over its words, which VoiceOver reads as one
  /// element, the count with its words, as given, such as "4 Photos
  /// Deleted".
  @MainActor
  func celebrationOfTheDeletion(_ countInWords: String) -> XCUIElement {
    deletionResult.staticTexts[countInWords]
  }

  /// The button that closes the Deletion's sheet once it is done.
  @MainActor
  var doneWithTheDeletion: XCUIElement {
    navigationBars["Delete Photos"].buttons["Done"]
  }

  /// Goes to the Reviewed tab, where another is selected, and waits until
  /// its Delete button shows, pinned (`assertTheDeleteButtonIsPinned()`).
  @MainActor
  func goToTheDeleteButton(file: StaticString = #filePath, line: UInt = #line) {
    goToTheReviewedTab(file: file, line: line)
    XCTAssertTrue(
      deleteButton.waitForExistence(timeout: 10), "no Delete button", file: file, line: line)
    assertTheDeleteButtonIsPinned(file: file, line: line)
  }

  /// Asserts that the Delete button shows whole, without a swipe, at the
  /// bottom of the screen right above the tab bar, with the line under it
  /// where it waits.
  @MainActor
  func assertTheDeleteButtonIsPinned(file: StaticString = #filePath, line: UInt = #line) {
    let (button, bar) = (deleteButton.frame, tabBar.frame)
    XCTAssertTrue(deleteButton.isHittable, "the Delete button is hidden", file: file, line: line)
    XCTAssertTrue(
      frame.contains(button), "the Delete button at \(button) lies past the screen", file: file,
      line: line)
    XCTAssertLessThanOrEqual(
      button.maxY, bar.minY, "the Delete button lies over the tab bar", file: file, line: line)
    XCTAssertGreaterThan(
      button.maxY, bar.minY - 100, "the Delete button at \(button) lies far above the tab bar",
      file: file, line: line)
  }

  /// Waits until the Delete button says that it deletes that many Photos,
  /// on the Reviewed tab (`goToTheDeleteButton()`).
  @MainActor
  func assertTheDeleteButtonDeletes(
    photos: Int, file: StaticString = #filePath, line: UInt = #line
  ) {
    goToTheDeleteButton(file: file, line: line)
    XCTAssertEqual(
      deleteButton.label, photos == 1 ? "Delete 1 Photo" : "Delete \(photos) Photos", file: file,
      line: line)
  }

  /// Taps the Delete button on the Reviewed tab, once it can be tapped, and
  /// waits for the summary.
  @MainActor
  func openTheDeletionSummary(file: StaticString = #filePath, line: UInt = #line) {
    goToTheDeleteButton(file: file, line: line)
    XCTAssertTrue(
      deleteButton.wait(for: \.isEnabled, toEqual: true, timeout: 30), "the Delete button waits",
      file: file, line: line)
    deleteButton.tap()
    XCTAssertTrue(
      confirmDeletion.waitForExistence(timeout: 10), "no summary", file: file, line: line)
  }

  /// Opens the summary and confirms the Deletion.
  @MainActor
  func confirmTheDeletion(file: StaticString = #filePath, line: UInt = #line) {
    openTheDeletionSummary(file: file, line: line)
    confirmDeletion.tap()
  }

  /// Waits for the Stand-ins' question to delete that many Photos, and
  /// returns it.
  @MainActor
  func standInsQuestion(
    toDelete photos: Int, file: StaticString = #filePath, line: UInt = #line
  ) -> XCUIElement {
    let question = standInsQuestionToDelete
    XCTAssertTrue(
      question.waitForExistence(timeout: 30), "the Stand-ins do not ask", file: file, line: line)
    XCTAssertEqual(
      question.label,
      "Stand-in: Allow “Photo Cleaner” to delete \(photos) photo\(photos == 1 ? "" : "s")?",
      file: file, line: line)
    return question
  }

  /// Answers the Stand-ins' question to delete with the button given,
  /// "Delete" or "Don’t Allow", and waits until it is gone.
  @MainActor
  func answer(
    _ question: XCUIElement, with button: String, file: StaticString = #filePath,
    line: UInt = #line
  ) {
    question.buttons[button].tap()
    XCTAssertTrue(question.waitForNonExistence(timeout: 10), file: file, line: line)
  }

  /// Waits for what the Deletion came to, and asserts that it says the text
  /// given: its headline, such as "Nothing Deleted", or, where it deleted
  /// Photos, the count of its Celebration with its words, which VoiceOver
  /// reads as one element, such as "4 Photos Deleted"
  /// (`celebrationOfTheDeletion(_:)`).
  @MainActor
  func assertTheDeletionCameTo(
    _ text: String, file: StaticString = #filePath, line: UInt = #line
  ) {
    XCTAssertTrue(
      deletionResult.waitForExistence(timeout: 30), "the Deletion does not end", file: file,
      line: line)
    XCTAssertTrue(deletionResult.staticTexts[text].exists, "no “\(text)”", file: file, line: line)
  }
}

extension XCTestCase {
  /// The app launched on the Stand-ins with the reviewed Fixture named, or
  /// one of its kin, on an empty store that holds its Decisions, answering
  /// a Deletion as `--deletion` names, where given, and in the locale named,
  /// such as `en_US`, or else the simulator's, once its Scan is complete, on
  /// the Similar Photos tab with its one Photo Group to review, while the
  /// Reviewed tab lists the two reviewed: of its three Photo Groups of three
  /// Photos each, newest first, the User reviewed the first, keeping its
  /// favorite copy, and the last, keeping its edited shot, and has yet to
  /// review the one between them, of a Photo and its two favorite copies.
  /// With `reducingMotion`, its screens move as under iOS's Reduce Motion
  /// (`reduceMotion()`).
  @MainActor
  func launchedOnTheReviewedPhotoGroups(
    fixture: String = "reviewed", answeringTheDeletion deletion: String? = nil,
    inTheLocale locale: String? = nil, reducingMotion: Bool = false,
    file: StaticString = #filePath, line: UInt = #line
  ) -> XCUIApplication {
    let app = XCUIApplication.onStandIns(fixture: fixture)
    if let deletion { app.setLaunchArgument("--deletion", to: deletion) }
    if let locale { app.setLaunchArgument("-AppleLocale", to: locale) }
    if reducingMotion { app.reduceMotion() }
    app.launch()
    app.scanUntilItIsComplete(photos: 13, file: file, line: line)
    app.assertTheTabs(toReview: [3], reviewed: [3, 3], file: file, line: line)
    return app
  }
}
