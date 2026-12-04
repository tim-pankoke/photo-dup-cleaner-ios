import XCTest

// What the UI tests find of the deletion, and how they go through it: the
// Delete button at the bottom of the Similar Photos screen, the deletion's
// summary and its confirm button, the Stand-ins' question to delete, which
// takes the place of iOS's, and what the deletion came to.

extension XCUIApplication {
  /// The Delete button at the bottom of the Similar Photos screen, which
  /// says how many Photos the deletion deletes, such as "Delete 4 Photos".
  @MainActor
  var deleteButton: XCUIElement {
    buttons["Delete Button"]
  }

  /// The summary's button that confirms the deletion.
  @MainActor
  var confirmDeletion: XCUIElement {
    buttons["Confirm Deletion"]
  }

  /// The Stand-ins' question to delete Photos, in place of iOS's.
  @MainActor
  var standInsQuestionToDelete: XCUIElement {
    alerts.matching(NSPredicate(format: "label BEGINSWITH %@", "Stand-in: Allow")).firstMatch
  }

  /// What the deletion came to, in its sheet.
  @MainActor
  var deletionResult: XCUIElement {
    otherElements["Deletion Result"]
  }

  /// The button that closes the deletion's sheet once it is done.
  @MainActor
  var doneWithTheDeletion: XCUIElement {
    navigationBars["Delete Photos"].buttons["Done"]
  }

  /// Scrolls down to the Delete button, at the bottom of the list, which
  /// the list makes only once it nears the screen, and waits until it shows
  /// whole.
  @MainActor
  func scrollDownToTheDeleteButton(file: StaticString = #filePath, line: UInt = #line) {
    for _ in 0..<5 {
      if deleteButton.waitForExistence(timeout: 2) { break }
      swipeUp()
    }
    XCTAssertTrue(deleteButton.exists, "no Delete button", file: file, line: line)
    scrollDown(to: deleteButton, file: file, line: line)
  }

  /// Waits until the Delete button says that it deletes that many Photos,
  /// scrolling down to it.
  @MainActor
  func assertTheDeleteButtonDeletes(
    photos: Int, file: StaticString = #filePath, line: UInt = #line
  ) {
    scrollDownToTheDeleteButton(file: file, line: line)
    XCTAssertEqual(
      deleteButton.label, photos == 1 ? "Delete 1 Photo" : "Delete \(photos) Photos", file: file,
      line: line)
  }

  /// Taps the Delete button, once it can be tapped, and waits for the
  /// summary.
  @MainActor
  func openTheDeletionSummary(file: StaticString = #filePath, line: UInt = #line) {
    scrollDownToTheDeleteButton(file: file, line: line)
    XCTAssertTrue(
      deleteButton.wait(for: \.isEnabled, toEqual: true, timeout: 30), "the Delete button waits",
      file: file, line: line)
    deleteButton.tap()
    XCTAssertTrue(
      confirmDeletion.waitForExistence(timeout: 10), "no summary", file: file, line: line)
  }

  /// Opens the summary and confirms the deletion.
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

  /// Waits for what the deletion came to, with its headline as given.
  @MainActor
  func assertTheDeletionCameTo(
    _ headline: String, file: StaticString = #filePath, line: UInt = #line
  ) {
    XCTAssertTrue(
      deletionResult.waitForExistence(timeout: 30), "the deletion does not end", file: file,
      line: line)
    XCTAssertTrue(
      deletionResult.staticTexts[headline].exists, "no “\(headline)”", file: file, line: line)
  }
}
