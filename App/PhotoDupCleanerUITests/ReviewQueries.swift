import XCTest

// What the UI tests find of reviewing, and how they check it: Done and Keep
// All on the Photo Group screen, and on the Photo Groups screen the Photo
// Groups to review, the Reviewed section and "All groups reviewed".

extension XCUIApplication {
  /// The buttons below the Photo Group screen's Photos that review it, Keep
  /// All and Done: apart from the other buttons named Done, such as the
  /// Settings' (`doneOnTheSettings`), which review nothing.
  @MainActor
  var reviewButtons: XCUIElement {
    descendants(matching: .any).matching(identifier: "Review").firstMatch
  }

  /// The Photo Group screen's button that confirms its Keepers as they are
  /// marked, and opens the next Photo Group to review.
  @MainActor
  var done: XCUIElement {
    reviewButtons.buttons["Done"]
  }

  /// The Photo Group screen's button that keeps all its Photos, and opens
  /// the next Photo Group to review.
  @MainActor
  var keepAll: XCUIElement {
    reviewButtons.buttons["Keep All"]
  }

  /// The header of the list's section of the Photo Groups the User reviewed,
  /// at its end.
  @MainActor
  var reviewedSection: XCUIElement {
    staticTexts["Reviewed"]
  }

  /// What the list says once every Photo Group it shows is reviewed: "All
  /// groups reviewed".
  @MainActor
  var allPhotoGroupsReviewed: XCUIElement {
    staticTexts["All groups reviewed"]
  }

  /// Waits until the list shows its Photo Groups, and asserts that it shows
  /// first those to review, and then, below the header of the Reviewed
  /// section, those reviewed, each as many Photos as given, in their order;
  /// and no Reviewed section where none is reviewed.
  @MainActor
  func assertTheList(
    toReview: [Int], reviewed: [Int], file: StaticString = #filePath, line: UInt = #line
  ) {
    assertTheScreenLists(photoGroups: toReview.count + reviewed.count, file: file, line: line)
    for (index, photos) in (toReview + reviewed).enumerated() {
      XCTAssertTrue(
        photoGroups.element(boundBy: index).staticTexts["\(photos) photos"].exists,
        "Photo Group \(index + 1) of \(photos) photos", file: file, line: line)
    }
    guard !reviewed.isEmpty else {
      XCTAssertFalse(reviewedSection.exists, "a Reviewed section", file: file, line: line)
      return
    }
    XCTAssertTrue(
      reviewedSection.waitForExistence(timeout: 10), "no Reviewed section", file: file,
      line: line)
    // By the header's middle: its frame reaches a fraction of a point into
    // the row below it.
    let header = reviewedSection.frame.midY
    if !toReview.isEmpty {
      XCTAssertLessThan(
        photoGroups.element(boundBy: toReview.count - 1).frame.maxY, header,
        "the last Photo Group to review lies below the Reviewed section's header", file: file,
        line: line)
    }
    XCTAssertGreaterThan(
      photoGroups.element(boundBy: toReview.count).frame.minY, header,
      "the first Photo Group reviewed lies above the Reviewed section's header", file: file,
      line: line)
  }
}
