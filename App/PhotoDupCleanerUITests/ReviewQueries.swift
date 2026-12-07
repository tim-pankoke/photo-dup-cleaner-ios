import XCTest

// What the UI tests find of reviewing: Done and Keep All on the Photo Group
// screen, and those a swipe on a row of the Similar Photos tab reveals, with
// the swipes; on the tabs "All groups reviewed" with its button "Go to
// Reviewed", and what the Reviewed tab says without a reviewed Photo Group;
// and the app launched on the Photo Groups to review of the series Fixture.
// What each tab lists is in TabQueries.swift.

extension XCUIApplication {
  /// The app launched on the Stand-ins with the series Fixture, once its
  /// Scan is complete, on the Similar Photos tab with its two Photo Groups,
  /// both to review, newest first: its first Photo with its copy saved a
  /// month later, two Photos, of which the Suggestion keeps one, and the four
  /// shots of its series, of which it keeps one; while the Reviewed tab lists
  /// none. With `reducingMotion`, its screens move as under iOS's Reduce
  /// Motion (`reduceMotion()`).
  @MainActor
  static func launchedOnTheSeriesScanned(
    reducingMotion: Bool = false, file: StaticString = #filePath, line: UInt = #line
  ) -> XCUIApplication {
    let app = onStandIns(fixture: "series")
    if reducingMotion { app.reduceMotion() }
    app.launch()
    app.scanUntilItIsComplete(photos: 12, file: file, line: line)
    app.assertTheTabs(toReview: [2, 4], reviewed: [], file: file, line: line)
    app.assertTheTabBar(selecting: .similarPhotos, file: file, line: line)
    return app
  }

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
  /// and at least one is reviewed: "All groups reviewed", as the Celebration
  /// of the last review (spec 0006), which VoiceOver reads as one, with how
  /// many Photo Groups the Reviewed tab lists, as "All groups reviewed, 2
  /// groups on the Reviewed tab", and which the query finds by its
  /// identifier, "All groups reviewed", alone: XCTest finds its title inside
  /// it too, a text of that label.
  @MainActor
  var allPhotoGroupsReviewed: XCUIElement {
    staticTexts.matching(NSPredicate(format: "identifier == %@", "All groups reviewed")).firstMatch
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

  /// The button "Done" that a swipe to the left reveals at the trailing
  /// edge of a row of the Similar Photos tab, apart from the Photo Group
  /// screen's (`done`): in the tab's list.
  @MainActor
  var doneBySwipe: XCUIElement {
    collectionViews.firstMatch.buttons["Done"]
  }

  /// The button "Keep All" that a swipe to the right reveals at the leading
  /// edge of a row of the Similar Photos tab, apart from the Photo Group
  /// screen's (`keepAll`): in the tab's list.
  @MainActor
  var keepAllBySwipe: XCUIElement {
    collectionViews.firstMatch.buttons["Keep All"]
  }
}

/// Which way a swipe on a row of a list goes: to the left, which reveals
/// the buttons at its trailing edge, or to the right, which reveals those at
/// its leading edge.
enum SwipeDirection {
  case left
  case right
}

extension XCUIElement {
  /// Swipes the row all the way across, in the direction given, and past its
  /// far edge, as the User does to act at once: a full swipe, which performs
  /// the first button at that edge. On a row without buttons there, the list
  /// takes it as nothing, since the finger leaves the row before it lifts.
  @MainActor
  func swipeAllTheWay(_ direction: SwipeDirection) {
    drag(direction, across: 1.15, velocity: .fast)
  }

  /// Swipes the row three tenths of the way across, in the direction given,
  /// slowly, and holds it there before letting go, as the User does to see
  /// the buttons at that edge without acting: a shorter swipe, which leaves
  /// them revealed for a tap.
  @MainActor
  func swipePartOfTheWay(_ direction: SwipeDirection) {
    drag(direction, across: 0.3, velocity: .slow)
  }

  /// Drags the row along its middle line, from near its right edge for a
  /// swipe to the left, and near its left edge for one to the right, across
  /// that part of its width, past its far edge where the part is more than
  /// what is left of it, at the velocity given, and holds it a moment before
  /// letting go.
  @MainActor
  private func drag(
    _ direction: SwipeDirection, across part: CGFloat, velocity: XCUIGestureVelocity
  ) {
    let start: CGFloat = direction == .left ? 0.95 : 0.05
    let end = direction == .left ? start - part : start + part
    coordinate(withNormalizedOffset: CGVector(dx: start, dy: 0.5)).press(
      forDuration: 0.05,
      thenDragTo: coordinate(withNormalizedOffset: CGVector(dx: end, dy: 0.5)),
      withVelocity: velocity, thenHoldForDuration: 0.2)
  }
}
