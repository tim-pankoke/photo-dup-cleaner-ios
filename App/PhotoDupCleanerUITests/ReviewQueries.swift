import XCTest

// What the UI tests find of reviewing: Done and Keep All on the Photo Group
// screen, and on the tabs "All groups reviewed" with its button "Go to
// Reviewed", and what the Reviewed tab says without a reviewed Photo Group.
// What each tab lists is in TabQueries.swift.

extension XCUIApplication {
  /// The buttons below the Photo Group screen's Photos that review it, Keep
  /// All and Done: apart from the other buttons named Done, such as the
  /// Settings' (`doneOnTheSettings`), which review nothing.
  @MainActor
  var reviewButtons: XCUIElement {
    descendants(matching: .any).matching(identifier: "Review").firstMatch
  }

  /// The Photo Group screen's button that confirms its Keepers as they are
  /// marked: on the Similar Photos tab it opens the next Photo Group to
  /// review, and on the Reviewed tab it returns to the list.
  @MainActor
  var done: XCUIElement {
    reviewButtons.buttons["Done"]
  }

  /// The Photo Group screen's button that keeps all its Photos: on the
  /// Similar Photos tab it opens the next Photo Group to review, and on the
  /// Reviewed tab it returns to the list.
  @MainActor
  var keepAll: XCUIElement {
    reviewButtons.buttons["Keep All"]
  }

  /// What the Similar Photos tab says once no Photo Group is left to review
  /// and at least one is reviewed: "All groups reviewed".
  @MainActor
  var allPhotoGroupsReviewed: XCUIElement {
    staticTexts["All groups reviewed"]
  }

  /// The button below "All groups reviewed" that selects the Reviewed tab.
  @MainActor
  var goToReviewed: XCUIElement {
    buttons["Go to Reviewed"]
  }

  /// The title of what the Reviewed tab says without a reviewed Photo
  /// Group.
  @MainActor
  var noReviewedPhotoGroups: XCUIElement {
    staticTexts["No Reviewed Groups"]
  }

  /// The line below "No Reviewed Groups".
  @MainActor
  var whatShowsOnTheReviewedTab: XCUIElement {
    staticTexts["Groups you finish with Done or Keep All show here, ready to delete."]
  }
}
