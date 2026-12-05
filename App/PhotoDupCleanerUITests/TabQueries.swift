import XCTest

// What the UI tests find of the tab bar and its two tabs (spec 0003): Similar
// Photos, with the Photo Groups to review, and Reviewed, with those reviewed
// and the Delete button; how they go from one tab to the other, and how they
// check what each lists. XCTest sees the screens of the tab selected alone:
// the other's are out of the app's window. So the queries of the Photo
// Groups, and of all else on a tab, find those of the tab selected.

extension XCUIApplication {
  /// The tab bar at the bottom of the screen.
  @MainActor
  var tabBar: XCUIElement {
    tabBars.firstMatch
  }

  /// The tab bar's button of the Similar Photos tab.
  @MainActor
  var similarPhotosTab: XCUIElement {
    tabBar.buttons["Similar Photos"]
  }

  /// The tab bar's button of the Reviewed tab.
  @MainActor
  var reviewedTab: XCUIElement {
    tabBar.buttons["Reviewed"]
  }

  /// Taps the Similar Photos tab, where another is selected, and waits until
  /// it is selected (`select(_:)`).
  @MainActor
  func goToTheSimilarPhotosTab(file: StaticString = #filePath, line: UInt = #line) {
    select(similarPhotosTab, file: file, line: line)
  }

  /// Taps the Reviewed tab, where another is selected, and waits until it
  /// is selected (`select(_:)`).
  @MainActor
  func goToTheReviewedTab(file: StaticString = #filePath, line: UInt = #line) {
    select(reviewedTab, file: file, line: line)
  }

  /// Taps the tab given, where it is not the one selected, as the User does
  /// to look at it, and waits until it is selected. A tap on the tab selected
  /// would return it to its list, from the Photo Group screen open on it.
  @MainActor
  private func select(_ tab: XCUIElement, file: StaticString, line: UInt) {
    XCTAssertTrue(tab.waitForExistence(timeout: 10), "no tab", file: file, line: line)
    if !tab.isSelected { tab.tap() }
    XCTAssertTrue(
      tab.wait(for: \.isSelected, toEqual: true, timeout: 10), "\(tab.label) is not selected",
      file: file, line: line)
  }

  /// Asserts that the tab bar shows the two tabs, Similar Photos and
  /// Reviewed, in that order and no other, without a badge, of which the one
  /// named is selected.
  @MainActor
  func assertTheTabBar(
    selecting selected: String, file: StaticString = #filePath, line: UInt = #line
  ) {
    XCTAssertTrue(tabBar.waitForExistence(timeout: 10), "no tab bar", file: file, line: line)
    let tabs = tabBar.buttons.allElementsBoundByIndex
    XCTAssertEqual(tabs.map(\.label), ["Similar Photos", "Reviewed"], file: file, line: line)
    for tab in tabs {
      XCTAssertEqual(
        tab.isSelected, tab.label == selected, "\(tab.label) selected", file: file, line: line)
      // A badge would be the tab's value, such as "3".
      XCTAssertEqual(
        tab.value as? String ?? "", "", "the badge of \(tab.label)", file: file, line: line)
    }
  }

  /// Waits until the tab selected lists that many Photo Groups, and asserts
  /// that each holds as many Photos as given, in their order; where it lists
  /// none on the Reviewed tab, that it says "No Reviewed Groups".
  @MainActor
  func assertTheTabLists(_ photos: [Int], file: StaticString = #filePath, line: UInt = #line) {
    assertTheScreenLists(photoGroups: photos.count, file: file, line: line)
    for (index, count) in photos.enumerated() {
      XCTAssertTrue(
        photoGroups.element(boundBy: index).staticTexts["\(count) photos"].exists,
        "Photo Group \(index + 1) of \(count) photos", file: file, line: line)
    }
    if photos.isEmpty, reviewedTab.isSelected {
      XCTAssertTrue(
        noReviewedGroups.waitForExistence(timeout: 10), "no “No Reviewed Groups”", file: file,
        line: line)
    }
  }

  /// Asserts what each tab lists, each on its list: the Similar Photos tab
  /// the Photo Groups to review, and the Reviewed tab those reviewed, each as
  /// many Photos as given, in their order (`assertTheTabLists(_:)`). It
  /// looks at the tab not selected first, and ends on the one selected, as
  /// it found them.
  @MainActor
  func assertTheTabs(
    toReview: [Int], reviewed: [Int], file: StaticString = #filePath, line: UInt = #line
  ) {
    let tabs = [(similarPhotosTab, toReview), (reviewedTab, reviewed)]
    let onReviewed = reviewedTab.waitForExistence(timeout: 10) && reviewedTab.isSelected
    for (tab, photos) in onReviewed ? tabs : tabs.reversed() {
      select(tab, file: file, line: line)
      assertTheTabLists(photos, file: file, line: line)
    }
  }
}
