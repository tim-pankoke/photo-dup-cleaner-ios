import XCTest

// What the UI tests find of the tab bar and its two tabs (spec 0003): Similar
// Photos, with the Photo Groups to review, and Reviewed, with those reviewed
// and the Delete button; how they go from one tab to the other, and how they
// check what each lists, and the number of Photo Groups each says it lists
// under its title (spec 0004). XCTest sees the screens of the tab selected
// alone: the other's are out of the app's window. So the queries of the Photo
// Groups, and of all else on a tab, find those of the tab selected.

/// The tabs of the tab bar, in its order, each by its title, which its
/// button in the tab bar shows, and the navigation bar over its list.
enum PhotoGroupsTab: String, CaseIterable {
  case similarPhotos = "Similar Photos"
  case reviewed = "Reviewed"

  /// What the tab's navigation bar says under its title where it lists that
  /// many Photo Groups, fewer than a thousand (spec 0004): "2 groups to
  /// review" on Similar Photos and "2 groups" on Reviewed, "1 group" in the
  /// singular; nil where it lists none, and says nothing.
  func subtitle(listing count: Int) -> String? {
    guard count > 0 else { return nil }
    let groups = count == 1 ? "1 group" : "\(count) groups"
    return self == .similarPhotos ? groups + " to review" : groups
  }
}

extension XCUIApplication {
  /// The tab bar at the bottom of the screen.
  @MainActor
  var tabBar: XCUIElement {
    tabBars.firstMatch
  }

  /// The tab bar's button of the Similar Photos tab.
  @MainActor
  var similarPhotosTab: XCUIElement {
    tabBar.buttons[PhotoGroupsTab.similarPhotos.rawValue]
  }

  /// The tab bar's button of the Reviewed tab.
  @MainActor
  var reviewedTab: XCUIElement {
    tabBar.buttons[PhotoGroupsTab.reviewed.rawValue]
  }

  /// The tab selected in the tab bar.
  @MainActor
  var selectedTab: PhotoGroupsTab {
    reviewedTab.isSelected ? .reviewed : .similarPhotos
  }

  /// The navigation bar of the tab given, over its list, which holds its
  /// title and its Settings button.
  @MainActor
  func navigationBar(of tab: PhotoGroupsTab) -> XCUIElement {
    navigationBars[tab.rawValue]
  }

  /// The subtitle of the navigation bar of the tab given, under its title,
  /// which says how many Photo Groups the tab lists (spec 0004), such as "12
  /// groups to review": the bar's one text besides its title. Where the tab
  /// lists none, it does not exist.
  @MainActor
  func subtitle(of tab: PhotoGroupsTab) -> XCUIElement {
    navigationBar(of: tab).staticTexts.matching(NSPredicate(format: "label != %@", tab.rawValue))
      .firstMatch
  }

  /// Waits until the navigation bar of the tab selected says under its title
  /// the subtitle given, such as "12 groups to review", within the time
  /// given; or, where it is nil, asserts that it says nothing there.
  @MainActor
  func assertTheSubtitle(
    _ expected: String?, within timeout: TimeInterval = 10, file: StaticString = #filePath,
    line: UInt = #line
  ) {
    let tab = selectedTab
    let bar = navigationBar(of: tab)
    XCTAssertTrue(
      bar.waitForExistence(timeout: 10), "no navigation bar of \(tab.rawValue)", file: file,
      line: line)
    let subtitle = subtitle(of: tab)
    if let expected {
      XCTAssertTrue(
        bar.staticTexts[expected].waitForExistence(timeout: timeout),
        "\(tab.rawValue) says \(subtitle.exists ? "“\(subtitle.label)”" : "nothing") under its title",
        file: file, line: line)
      XCTAssertEqual(subtitle.label, expected, file: file, line: line)
    } else {
      XCTAssertTrue(
        subtitle.waitForNonExistence(timeout: timeout),
        "\(tab.rawValue) says “\(subtitle.label)” under its title", file: file, line: line)
    }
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
  /// to look at it, until it is selected (`tapUntilItIsSelected()`). A tap on
  /// the tab selected would return it to its list, from the Photo Group
  /// screen open on it.
  @MainActor
  private func select(_ tab: XCUIElement, file: StaticString, line: UInt) {
    XCTAssertTrue(tab.waitForExistence(timeout: 10), "no tab", file: file, line: line)
    XCTAssertTrue(
      tab.isSelected || tab.tapUntilItIsSelected(), "\(tab.label) is not selected", file: file,
      line: line)
  }

  /// Asserts that the tab bar shows the two tabs, Similar Photos and
  /// Reviewed, in that order and no other, without a badge, of which the one
  /// given is selected.
  @MainActor
  func assertTheTabBar(
    selecting selected: PhotoGroupsTab, file: StaticString = #filePath, line: UInt = #line
  ) {
    XCTAssertTrue(tabBar.waitForExistence(timeout: 10), "no tab bar", file: file, line: line)
    let tabs = tabBar.buttons.allElementsBoundByIndex
    XCTAssertEqual(
      tabs.map(\.label), PhotoGroupsTab.allCases.map(\.rawValue), file: file, line: line)
    for tab in tabs {
      XCTAssertEqual(
        tab.isSelected, tab.label == selected.rawValue, "\(tab.label) selected", file: file,
        line: line)
      // A badge would be the tab's value, such as "3".
      XCTAssertEqual(
        tab.value as? String ?? "", "", "the badge of \(tab.label)", file: file, line: line)
    }
  }

  /// Waits until the tab selected lists a Photo Group for each number given,
  /// as once the library check has dropped the Photos that are gone, and
  /// asserts that each holds that many Photos, in their order, and that the
  /// tab says under its title how many it lists, or nothing where it lists
  /// none (`assertTheSubtitle(_:)`); where it lists none on the Reviewed
  /// tab, that it says "No Reviewed Groups".
  @MainActor
  func assertTheTabLists(
    photoGroupsOf photos: [Int], file: StaticString = #filePath, line: UInt = #line
  ) {
    let counted = XCTNSPredicateExpectation(
      predicate: NSPredicate(format: "count == %d", photos.count), object: photoGroups)
    _ = XCTWaiter.wait(for: [counted], timeout: 30)
    XCTAssertEqual(photoGroups.count, photos.count, "Photo Groups", file: file, line: line)
    for (index, count) in photos.enumerated() {
      XCTAssertTrue(
        photoGroups.element(boundBy: index).staticTexts["\(count) photos"].exists,
        "Photo Group \(index + 1) of \(count) photos", file: file, line: line)
    }
    let tab = selectedTab
    assertTheSubtitle(tab.subtitle(listing: photos.count), file: file, line: line)
    if photos.isEmpty, tab == .reviewed {
      XCTAssertTrue(
        noReviewedPhotoGroups.waitForExistence(timeout: 10), "no “No Reviewed Groups”",
        file: file, line: line)
    }
  }

  /// Asserts what each tab lists, each on its list: the Similar Photos tab
  /// the Photo Groups to review, and the Reviewed tab those reviewed, each as
  /// many Photos as given, in their order
  /// (`assertTheTabLists(photoGroupsOf:)`). It looks at the tab not selected
  /// first, and ends on the one selected, as it found them.
  @MainActor
  func assertTheTabs(
    toReview: [Int], reviewed: [Int], file: StaticString = #filePath, line: UInt = #line
  ) {
    let tabs = [(similarPhotosTab, toReview), (reviewedTab, reviewed)]
    let onReviewed = reviewedTab.waitForExistence(timeout: 10) && reviewedTab.isSelected
    for (tab, photos) in onReviewed ? tabs : tabs.reversed() {
      select(tab, file: file, line: line)
      assertTheTabLists(photoGroupsOf: photos, file: file, line: line)
    }
  }
}

extension XCUIElement {
  /// Taps the element, which is not selected, as a tab, a Photo in the
  /// Stand-ins' picker or an Access on their page of the app in Settings,
  /// and waits until it is selected; where it is not within five seconds,
  /// taps it once more, and waits ten seconds more: true where it is
  /// selected then. A simulator under load, as a clone of a full make e2e
  /// beside another run is, now and then loses a tap, on several of its
  /// clones at the same moment.
  @MainActor
  func tapUntilItIsSelected() -> Bool {
    tap()
    if wait(for: \.isSelected, toEqual: true, timeout: 5) { return true }
    if !isSelected { tap() }
    return wait(for: \.isSelected, toEqual: true, timeout: 10)
  }
}
