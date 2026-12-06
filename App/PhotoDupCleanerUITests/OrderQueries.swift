import XCTest

// What the UI tests find of the order of the Photo Groups to review (spec
// 0005): the menu "Sort By" in the navigation bar of the Similar Photos tab,
// its two orders and the one marked, how they choose one, and the Photo
// Groups of the photo-groups-of-many-sizes Fixture, which lie in another
// order of their sizes than newest first. What each tab lists is in
// TabQueries.swift.

/// The orders of the Photo Groups to review, in the menu's order, each by its
/// name there.
enum PhotoGroupOrder: String, CaseIterable {
  case newest = "Newest"
  case mostPhotos = "Most Photos"
}

/// The photo-groups-of-many-sizes Fixture (`Fixture.photoGroupsOfManySizes`
/// in Core): five Photos, an hour apart, the first on 1 June 2026 at 10:00
/// UTC, and copies of each, of which a Scan forms one Photo Group of each
/// Photo, of the day of its last copy, saved as many weeks after the Photo
/// as its number. The tests name each Photo Group by the number of its
/// Photo, from 1 to 5.
enum PhotoGroupsOfManySizes {
  static let fixture = "photo-groups-of-many-sizes"
  /// The Fixture whose first copy of the second Photo is gone once the app
  /// first left the foreground, as where the User deleted it in Photos.
  static let fixtureChangingWhileAway = "photo-groups-of-many-sizes-changing-while-away"
  /// How many Photos it holds.
  static let photos = 15
  /// Its Photo Groups newest first, by the numbers of their Photos.
  static let newestFirst = [5, 4, 3, 2, 1]
  /// Its Photo Groups under Most Photos: of four Photos, of the fourth and
  /// the second Photo, the newer first; of three, of the third; and of two,
  /// of the fifth and the first, the newer first.
  static let mostPhotosFirst = [4, 2, 3, 5, 1]

  /// How many copies of the Photo of the number given the Fixture holds.
  private static let copies = [1, 3, 2, 3, 1]

  /// How many Photos the Photo Group of the Photo of the number given holds:
  /// the Photo and its copies.
  static func size(ofThePhotoGroupOf number: Int) -> Int {
    copies[number - 1] + 1
  }

  /// When the newest Photo of the Photo Group of the Photo of the number
  /// given was saved, its last copy, by which its row shows its day: as many
  /// weeks after its Photo as that number.
  static func newest(ofThePhotoGroupOf number: Int) -> Date {
    let photo = 1_780_308_000 + TimeInterval(number - 1) * 3_600
    return Date(timeIntervalSince1970: photo + TimeInterval(number) * 7 * 86_400)
  }
}

extension XCUIApplication {
  /// The button "Sort By" in the navigation bar of the Similar Photos tab,
  /// beside its Settings button, which opens the menu of the orders.
  @MainActor
  var sortBy: XCUIElement {
    navigationBar(of: .similarPhotos).buttons["Sort By"]
  }

  /// The title of the menu "Sort By", while it is open.
  @MainActor
  var sortByTitle: XCUIElement {
    collectionViews.staticTexts["Sort By"]
  }

  /// The order given in the menu "Sort By", while it is open: a button,
  /// selected where it is the order chosen, which shows a checkmark.
  @MainActor
  func order(_ order: PhotoGroupOrder) -> XCUIElement {
    collectionViews.buttons[order.rawValue]
  }

  /// Taps "Sort By", once it shows, and waits until its menu shows, with its
  /// title and its two orders.
  @MainActor
  func openSortBy(file: StaticString = #filePath, line: UInt = #line) {
    XCTAssertTrue(sortBy.waitForExistence(timeout: 10), "no Sort By", file: file, line: line)
    sortBy.tap()
    XCTAssertTrue(
      sortByTitle.waitForExistence(timeout: 10), "no menu titled Sort By", file: file, line: line)
    for order in PhotoGroupOrder.allCases {
      XCTAssertTrue(
        self.order(order).exists, "no \(order.rawValue) in the menu", file: file, line: line)
    }
  }

  /// Asserts that the menu "Sort By", open, marks the order given alone, in
  /// the menu's order: Newest, then Most Photos.
  @MainActor
  func assertTheMenuMarks(
    _ chosen: PhotoGroupOrder, file: StaticString = #filePath, line: UInt = #line
  ) {
    let orders = PhotoGroupOrder.allCases.map(order)
    XCTAssertLessThan(
      orders[0].frame.midY, orders[1].frame.midY, "the orders’ order", file: file, line: line)
    for (order, button) in zip(PhotoGroupOrder.allCases, orders) {
      XCTAssertEqual(
        button.isSelected, order == chosen, "\(order.rawValue) marked", file: file, line: line)
    }
  }

  /// Chooses the order given in the menu "Sort By", as the User does, and
  /// waits until the menu is gone.
  @MainActor
  func choose(_ order: PhotoGroupOrder, file: StaticString = #filePath, line: UInt = #line) {
    openSortBy(file: file, line: line)
    self.order(order).tap()
    XCTAssertTrue(
      sortByTitle.waitForNonExistence(timeout: 10), "the menu stays open", file: file, line: line)
  }

  /// Asserts that the navigation bar of the tab selected holds no "Sort By",
  /// once it shows its Settings button: as on the Reviewed tab, and on the
  /// Similar Photos tab where it lists no Photo Group.
  @MainActor
  func assertNoSortBy(file: StaticString = #filePath, line: UInt = #line) {
    let bar = navigationBar(of: selectedTab)
    XCTAssertTrue(
      bar.buttons["Settings"].waitForExistence(timeout: 10), "no Settings button", file: file,
      line: line)
    XCTAssertFalse(bar.buttons["Sort By"].exists, "Sort By shows", file: file, line: line)
  }

  /// Asserts that the tab selected lists the Photo Groups of the
  /// photo-groups-of-many-sizes Fixture given, by the numbers of their
  /// Photos, in their order, each of as many Photos as it holds, and of the
  /// day of its newest Photo (`assertTheTabLists(photoGroupsOf:)`).
  @MainActor
  func assertTheTabLists(
    photoGroupsOfManySizes numbers: [Int], file: StaticString = #filePath, line: UInt = #line
  ) {
    assertTheTabLists(
      photoGroupsOfManySizes: numbers.map {
        (
          PhotoGroupsOfManySizes.size(ofThePhotoGroupOf: $0),
          PhotoGroupsOfManySizes.newest(ofThePhotoGroupOf: $0)
        )
      }, file: file, line: line)
  }

  /// Asserts that the tab selected lists Photo Groups of the sizes and
  /// newest Photos given, in their order, as
  /// `assertTheTabLists(photoGroupsOfManySizes:)` does, for those of a
  /// Scan that analyzed some of the Photos.
  @MainActor
  func assertTheTabLists(
    photoGroupsOfManySizes photoGroups: [(photos: Int, newest: Date)],
    file: StaticString = #filePath, line: UInt = #line
  ) {
    assertTheTabLists(photoGroupsOf: photoGroups.map(\.photos), file: file, line: line)
    for (index, photoGroup) in photoGroups.enumerated() {
      let shown = self.photoGroups.element(boundBy: index)
      XCTAssertEqual(
        shown.staticTexts["Date"].label,
        photoGroup.newest.formatted(date: .abbreviated, time: .omitted),
        "the day of Photo Group \(index + 1)", file: file, line: line)
    }
  }

  /// Waits until the Photo Group screen shows the Photo Group of the
  /// photo-groups-of-many-sizes Fixture's Photo of the number given: as many
  /// Photos as it holds, of which the first, the newest, was taken when its
  /// last copy was saved.
  @MainActor
  func assertThePhotoGroupScreenShows(
    photoGroupOfManySizes number: Int, file: StaticString = #filePath, line: UInt = #line
  ) {
    assertThePhotoGroupScreenShows(
      photos: PhotoGroupsOfManySizes.size(ofThePhotoGroupOf: number), file: file, line: line)
    XCTAssertEqual(
      gridPhotos.element(boundBy: 0).staticTexts["Date"].label,
      PhotoGroupsOfManySizes.newest(ofThePhotoGroupOf: number).formatted(
        date: .abbreviated, time: .shortened), "its newest Photo", file: file, line: line)
  }
}
