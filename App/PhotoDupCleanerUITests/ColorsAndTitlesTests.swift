import XCTest

// The app's own colors, the green Keep mark and the rounded titles (spec
// 0006, Colors, The Keep mark and Titles), each screen in light and in dark,
// the device's appearance set by the test (`inLightAndDark(_:_:)`): the
// accent on buttons, with the label on accent on those it fills, the Done
// swipe and the Scan's progress bar, keep on the Keep mark of a Keeper,
// danger on every destructive control the app draws, while it can be tapped,
// and notice on "Changed since your choice". Each test looks for the color
// among the pixels of what shows it (`assertShows(_:in:on:atLeast:)`). The
// rounded design of the titles, large and inline, shows in the screenshots
// alone.
final class ColorsAndTitlesTests: XCTestCase {
  override func setUp() {
    continueAfterFailure = false
  }

  /// The Similar Photos tab with a Photo Group changed since its Decision,
  /// fourth of five (`launchedWithAPhotoGroupChangedSinceItsDecision()`):
  /// its large title, and once its list scrolls, its inline title; the
  /// changed Photo Group's screen; and the Done swipe on its row.
  @MainActor
  func testTheSimilarPhotosTabShowsTheAppsColorsAndItsTitleLargeAndInline() {
    let app = launchedWithAPhotoGroupChangedSinceItsDecision()
    let list = app.collectionViews.firstMatch
    let changed = app.photoGroups.element(boundBy: 3)
    // The tap that opened the fourth Photo Group scrolled it into view.
    for _ in 0..<3 where !app.showsTheLargeTitle(of: .similarPhotos) { list.swipeDown() }
    XCTAssertTrue(
      app.showsTheLargeTitle(of: .similarPhotos),
      "no large title: \(app.titleFrames(of: .similarPhotos))")

    inLightAndDark { appearance in
      assertShows(
        .keep, in: appearance, on: app.photoGroups.firstMatch.keepMarks.firstMatch, atLeast: 0.3)
      // The button's element is its whole row, of which it fills a fifth.
      assertShows(.accent, in: appearance, on: app.findSimilarPhotos, atLeast: 0.1)
      assertShows(.labelOnAccent, in: appearance, on: app.findSimilarPhotos, atLeast: 0.002)
      screenshot(
        "1000-similar-photos-with-a-group-changed-since-its-decision-under-its-large-title",
        in: appearance)
    }

    list.swipeUp()

    let collapsed = XCTNSPredicateExpectation(
      predicate: NSPredicate { _, _ in
        app.showsTheInlineTitle(of: .similarPhotos) && !app.showsTheLargeTitle(of: .similarPhotos)
      }, object: nil)
    XCTAssertEqual(
      XCTWaiter.wait(for: [collapsed], timeout: 10), .completed,
      "the large title shows: \(app.titleFrames(of: .similarPhotos))")
    XCTAssertTrue(app.showsWhole(changed), "the changed Photo Group lies past the screen")
    inLightAndDark { appearance in
      assertShows(.notice, in: appearance, on: changed.changedSinceTheDecision, atLeast: 0.02)
      screenshot("1001-scrolled-similar-photos-shows-its-inline-title", in: appearance)
    }

    changed.tap()
    app.assertThePhotoGroupScreenShows(photos: 3)
    // Of the second Photo and its two later copies, each smaller, the
    // Suggestion keeps the second Photo, the oldest.
    assertKeepers([2], of: 3, in: app)
    inLightAndDark { appearance in
      assertShows(.notice, in: appearance, on: app.changedSinceTheDecision, atLeast: 0.02)
      assertShows(
        .keep, in: appearance, on: app.gridPhotos.element(boundBy: 2).keepToggle, atLeast: 0.1)
      assertShows(.accent, in: appearance, on: app.done, atLeast: 0.3)
      assertShows(.labelOnAccent, in: appearance, on: app.done, atLeast: 0.002)
      screenshot(
        "1002-the-photo-group-screen-with-its-keeper-and-photos-that-are-not", in: appearance)
    }

    app.backToSimilarPhotos.tap()
    changed.swipePartOfTheWay(.left)

    XCTAssertTrue(app.doneBySwipe.waitForExistence(timeout: 10), "no Done")
    inLightAndDark { appearance in
      assertShows(.accent, in: appearance, on: app.doneBySwipe, atLeast: 0.3)
      assertShows(.labelOnAccent, in: appearance, on: app.doneBySwipe, atLeast: 0.002)
      screenshot("1003-the-done-swipe-in-the-accent", in: appearance)
    }
  }

  /// On the screen of the copies-far-apart Fixture's Photo Group, the User
  /// marks the second Photo, the copy saved three months later, Keep beside
  /// the oldest, and opens it full-screen, where they toggle Keep off again.
  @MainActor
  func testTheKeepMarkOfAKeeperIsGreenAfterAToggleAndInTheFullScreenView() {
    let app = XCUIApplication.launchedOnThePhotoGroupOfTheCopies()
    let toggled = app.gridPhotos.element(boundBy: 1).keepToggle

    toggled.tap()

    assertKeepers([1, 2], of: 3, in: app)
    inLightAndDark { appearance in
      assertShows(.keep, in: appearance, on: toggled, atLeast: 0.1)
      screenshot("1004-the-keep-mark-after-a-toggle", in: appearance)
    }

    app.openFullScreen(photo: 1)

    assertFullScreenShowsTheCopies(photo: 1, in: app)
    let keep = app.belowThePhoto.keepToggle
    XCTAssertTrue(keep.isSelected, "the Photo shown is no Keeper")
    inLightAndDark(.darkInEither) { appearance in
      assertShows(.keep, in: .dark, on: keep, atLeast: 0.02)
      assertShows(.labelOnKeep, in: .dark, on: keep, atLeast: 0.002)
      screenshot("1005-the-full-screen-view-with-the-keep-mark-of-a-keeper", in: appearance)
    }

    keep.tap()

    XCTAssertTrue(keep.wait(for: \.isSelected, toEqual: false, timeout: 10), "the Photo stays")
    inLightAndDark(.darkInEither) { appearance in
      XCTAssertEqual(
        try? pixelCount(of: AppColor.keep.dark, in: keep), 0, "the empty mark is green")
      screenshot("1006-the-full-screen-view-with-the-empty-keep-mark", in: appearance)
    }
  }

  /// The reviewed Fixture, whose Deletion deletes four Photos: the Delete
  /// button of the Reviewed tab and Delete in the summary are in danger,
  /// while the Stand-ins' question to delete, which imitates iOS's, keeps
  /// iOS's red. "Don’t Allow" changes nothing, and closes the Deletion.
  @MainActor
  func testTheDeleteButtonsAreInDangerAndTheQuestionToDeleteKeepsIOSsRed() {
    let app = launchedOnTheReviewedPhotoGroups()
    app.goToTheDeleteButton()

    inLightAndDark { appearance in
      assertShows(.danger, in: appearance, on: app.deleteButton, atLeast: 0.3)
      assertShows(.labelOnDanger, in: appearance, on: app.deleteButton, atLeast: 0.002)
      screenshot("1007-the-reviewed-tab-with-the-delete-button-in-danger", in: appearance)
    }

    app.openTheDeletionSummary()

    inLightAndDark { appearance in
      assertShows(.danger, in: appearance, on: app.confirmDeletion, atLeast: 0.01)
      screenshot("1008-the-summary-of-a-deletion-with-delete-in-danger", in: appearance)
    }

    app.confirmDeletion.tap()

    let question = app.standInsQuestion(toDelete: 4)
    inLightAndDark { appearance in
      XCTAssertEqual(
        try? pixelCount(of: AppColor.danger.in(appearance), in: question.buttons["Delete"]), 0,
        "the question's Delete is in danger")
      screenshot("1009-the-stand-ins-question-to-delete-keeps-ioss-red", in: appearance)
    }
    app.answer(question, with: "Don’t Allow")
    XCTAssertTrue(app.deleteButton.waitForExistence(timeout: 10), "the Deletion stays open")
  }

  /// Over the summary of the reviewed Fixture's Deletion, the User leaves the
  /// app and returns to it, and the app checks for changes, as slowly as the
  /// Stand-ins read the library here, so that the test sees it: Delete in the
  /// summary waits (spec 0002, user story 52), drawn as iOS draws a disabled
  /// button, without the danger red of one that can be tapped, which it
  /// takes again once the Check is done.
  @MainActor
  func testDeleteInTheSummaryWaitsWithoutItsDangerRedWhileTheAppChecksForChanges() {
    let app = launchedOnTheReviewedPhotoGroups()
    app.terminate()
    app.readTheLibrary(takingSeconds: 15)
    app.launchAgainOnItsStore()
    // It waits for the Check of the launch.
    app.openTheDeletionSummary()

    sendToTheBackground(app)
    app.activate()

    XCTAssertTrue(
      app.confirmDeletion.wait(for: \.isEnabled, toEqual: false, timeout: 10),
      "Delete in the summary does not wait")
    inLightAndDark { appearance in
      XCTAssertEqual(
        try? pixelCount(of: AppColor.danger.in(appearance), in: app.confirmDeletion), 0,
        "Delete in the summary is in danger while it waits")
      screenshot(
        "1013-while-the-app-checks-for-changes-delete-in-the-summary-waits", in: appearance)
    }
    XCTAssertFalse(app.confirmDeletion.isEnabled, "the Check ended before the screenshots")

    XCTAssertTrue(app.confirmDeletion.wait(for: \.isEnabled, toEqual: true, timeout: 30))
    assertShows(.danger, in: .light, on: app.confirmDeletion, atLeast: 0.01)
  }

  /// Reset to Defaults at the end of the Settings, pulled up to the whole
  /// screen, is in danger, while their switch keeps iOS's colors; Advanced
  /// has its inline title rounded too.
  @MainActor
  func testResetInTheSettingsIsInDanger() {
    let app = XCUIApplication.onStandIns(fixture: "small")
    app.launch()
    XCTAssertTrue(app.noSimilarPhotosYet.waitForExistence(timeout: 10))
    openTheSettings(in: app)
    pullUpTheSettings(in: app)

    app.scrollDown(to: app.resetToDefaults)

    inLightAndDark { appearance in
      assertShows(.danger, in: appearance, on: app.resetToDefaults, atLeast: 0.01)
      screenshot("1010-the-settings-with-reset-in-danger", in: appearance)
    }

    openAdvanced(in: app)

    inLightAndDark { appearance in
      screenshot("1011-advanced-under-its-inline-title", in: appearance)
    }
  }

  /// The Stand-ins hold the Scan of the large Fixture once it is done with
  /// half its Photos, so that its progress bar shows half filled.
  @MainActor
  func testTheScansProgressBarIsInTheAccent() {
    let app = XCUIApplication.onStandIns(fixture: "large", holdingTheScanAfter: 50)
    app.launch()

    app.startAHeldScan(heldAfter: 50, of: 100)

    inLightAndDark { appearance in
      assertShows(.accent, in: appearance, on: app.progressIndicators.firstMatch, atLeast: 0.1)
      screenshot("1012-the-scans-progress-bar-in-the-accent", in: appearance)
    }
  }

  /// Under denied Access, "Open Settings" is filled with the accent, with
  /// the label on accent on it, as every button filled with it.
  @MainActor
  func testOpenSettingsWithoutAccessIsInTheAccentWithItsLabelOnIt() {
    let app = XCUIApplication.onStandIns(fixture: "small", access: "denied")
    app.launch()
    XCTAssertTrue(app.noAccessToPhotos.waitForExistence(timeout: 10))
    let openSettings = app.buttons["Open Settings"]

    inLightAndDark { appearance in
      assertShows(.accent, in: appearance, on: openSettings, atLeast: 0.3)
      assertShows(.labelOnAccent, in: appearance, on: openSettings, atLeast: 0.002)
      screenshot("1014-without-access-open-settings-in-the-accent", in: appearance)
    }
  }

  /// The app launched on the Stand-ins with the
  /// photo-groups-of-many-sizes-changing-while-away Fixture, once its Scan
  /// is complete: the User reviewed the Photo Group of its second Photo, of
  /// four, with Done, and left the app, while the first copy of that Photo
  /// was deleted in Photos. On the return, the Photo Group holds three, and
  /// is to review again, changed since its Decision, fourth of five on the
  /// Similar Photos tab, newest first.
  @MainActor
  private func launchedWithAPhotoGroupChangedSinceItsDecision(
    file: StaticString = #filePath, line: UInt = #line
  ) -> XCUIApplication {
    let app = XCUIApplication.onStandIns(fixture: PhotoGroupsOfManySizes.fixtureChangingWhileAway)
    app.launch()
    app.scanUntilItIsComplete(photos: PhotoGroupsOfManySizes.photos, file: file, line: line)
    app.openPhotoGroup(3, photos: 4, file: file, line: line)
    app.done.tap()
    app.assertThePhotoGroupScreenShows(photoGroupOfManySizesNumbered: 1, file: file, line: line)
    app.backToSimilarPhotos.tap()
    app.assertTheTabLists(photoGroupsOf: [2, 4, 3, 2], file: file, line: line)

    sendToTheBackground(app)
    app.activate()

    XCTAssertTrue(
      app.checkingForChanges.waitForNonExistence(timeout: 30), file: file, line: line)
    app.assertTheTabLists(photoGroupsOf: [2, 4, 3, 3, 2], file: file, line: line)
    XCTAssertEqual(
      (0..<5).map { app.photoGroups.element(boundBy: $0).changedSinceTheDecision.exists },
      [false, false, false, true, false], "the marks of a change", file: file, line: line)
    return app
  }
}

extension XCUIApplication {
  /// The texts that read as the title of the tab given, outside its tab bar:
  /// the large title above its list, until the list scrolls, and the inline
  /// title in its navigation bar.
  @MainActor
  fileprivate func titles(of tab: PhotoGroupsTab) -> [XCUIElement] {
    staticTexts.matching(NSPredicate(format: "label == %@", tab.rawValue)).allElementsBoundByIndex
      .filter { $0.exists && !tabBar.frame.contains($0.frame) }
  }

  /// Whether the tab given shows its large title: a title text shows, as
  /// tall as the large title's size makes it.
  @MainActor
  fileprivate func showsTheLargeTitle(of tab: PhotoGroupsTab) -> Bool {
    titles(of: tab).contains { $0.isHittable && $0.frame.height > 30 }
  }

  /// Whether the tab given shows its inline title: a title text shows, as
  /// tall as the inline title's size makes it.
  @MainActor
  fileprivate func showsTheInlineTitle(of tab: PhotoGroupsTab) -> Bool {
    titles(of: tab).contains { $0.isHittable && $0.frame.height <= 30 }
  }

  /// The frames of the title texts of the tab given, and whether each can be
  /// tapped, for a failure to name.
  @MainActor
  fileprivate func titleFrames(of tab: PhotoGroupsTab) -> String {
    titles(of: tab).map { "\($0.frame) hittable: \($0.isHittable)" }.joined(separator: "; ")
  }
}
