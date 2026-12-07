import XCTest

// The Celebration of a Deletion (spec 0006, The Celebrations), on the
// Stand-ins: where a Deletion deleted Photos, what it came to is the
// Celebration: the burst, in the yellow of the Celebrations around a disc
// with its dark checkmark, the number of Photos deleted, in large rounded
// numbers, over "Photos Deleted", which VoiceOver reads as one, as "4 Photos
// Deleted", and "They are in Recently Deleted in Photos." under it
// (`assertTheCelebration(count:words:in:)`). "Nothing Deleted", "Could Not
// Delete" and "Nothing to Delete" show no Celebration, as before it, and the
// line on the Photo Groups sent back for review stays under each result.
// Each screen in light and in dark, the device's appearance set by the test
// (`inLightAndDark(_:_:)`). The burst plays once, as the result shows, and
// shows still under Reduce Motion; its motion, and the haptics, success as a
// Deletion deleted Photos and error where it could not delete, show in no
// screenshot, and the review of the ticket checks them (spec 0006, Testing
// Decisions).
final class CelebrationOfADeletionTests: XCTestCase {
  override func setUp() {
    continueAfterFailure = false
  }

  @MainActor
  func testADeletionThatDeletedPhotosEndsOnItsCelebration() {
    let app = launchedOnTheReviewedPhotoGroups()
    app.confirmTheDeletion()

    app.answer(app.standInsQuestion(toDelete: 4), with: "Delete")

    let celebration = assertTheCelebration(count: "4", words: "Photos Deleted", in: app)
    XCTAssertFalse(app.staticText(matching: "Photos changed since your review.*").exists)
    inLightAndDark { appearance in
      assertShowsTheBurst(on: celebration, in: appearance)
      screenshot("1110-a-deletion-that-deleted-photos-ends-on-its-celebration", in: appearance)
    }
  }

  /// The series Fixture, whose first Photo Group, of a Photo and its copy,
  /// the User reviews with Done by a swipe, keeping one, as its Suggestion
  /// does: a Deletion deletes one Photo, "Photo" in the singular.
  @MainActor
  func testADeletionOfOnePhotoCelebratesOnePhoto() {
    let app = XCUIApplication.launchedOnTheSeriesScanned()
    app.photoGroups.element(boundBy: 0).swipeAllTheWay(.left)
    app.assertTheTabLists(photoGroupsOf: [4])
    app.assertTheDeleteButtonDeletes(photos: 1)
    app.confirmTheDeletion()

    app.answer(app.standInsQuestion(toDelete: 1), with: "Delete")

    let celebration = assertTheCelebration(count: "1", words: "Photo Deleted", in: app)
    inLightAndDark { appearance in
      assertShowsTheBurst(on: celebration, in: appearance)
      screenshot("1111-a-deletion-of-one-photo-celebrates-one-photo", in: appearance)
    }
  }

  /// The reviewed-changing-before-deleting Fixture: right before deleting,
  /// the app finds a Photo of the newest Photo Group changed, which comes
  /// back for review, and deletes the two shots alone.
  @MainActor
  func testTheCelebrationOfADeletionKeepsTheLineOnThePhotoGroupsSentBackForReview() {
    let app = launchedOnTheReviewedPhotoGroups(fixture: "reviewed-changing-before-deleting")
    app.confirmTheDeletion()

    app.answer(app.standInsQuestion(toDelete: 2), with: "Delete")

    let celebration = assertTheCelebration(count: "2", words: "Photos Deleted", in: app)
    assertTheLine(
      "Photos changed since your review, so 1 group came back for review.",
      liesUnder: app.deletionResult.staticTexts["They are in Recently Deleted in Photos."],
      in: app)
    inLightAndDark { appearance in
      assertShowsTheBurst(on: celebration, in: appearance)
      screenshot(
        "1112-the-celebration-of-a-deletion-keeps-the-line-on-groups-sent-back-for-review",
        in: appearance)
    }
  }

  @MainActor
  func testUnderReduceMotionTheCelebrationOfADeletionShowsStill() {
    let app = launchedOnTheReviewedPhotoGroups(reducingMotion: true)
    app.confirmTheDeletion()

    app.answer(app.standInsQuestion(toDelete: 4), with: "Delete")

    let celebration = assertTheCelebration(count: "4", words: "Photos Deleted", in: app)
    inLightAndDark { appearance in
      assertShowsTheBurst(on: celebration, in: appearance)
      screenshot(
        "1113-under-reduce-motion-the-celebration-of-a-deletion-shows-still", in: appearance)
    }
  }

  /// The reviewed-changing-before-deleting Fixture, whose Photo Group sent
  /// back for review keeps the result from closing as Don't Allow otherwise
  /// does, since the Deletion changed the app.
  @MainActor
  func testNothingDeletedShowsNoCelebration() {
    let app = launchedOnTheReviewedPhotoGroups(fixture: "reviewed-changing-before-deleting")
    app.confirmTheDeletion()

    app.answer(app.standInsQuestion(toDelete: 2), with: "Don’t Allow")

    app.assertTheDeletionCameTo("Nothing Deleted")
    assertTheLine(
      "Photos changed since your review, so 1 group came back for review.",
      liesUnder: app.deletionResult.staticTexts["Nothing Deleted"], in: app)
    inLightAndDark { appearance in
      assertShowsNoBurst(on: app.deletionResult, in: appearance)
      screenshot("1114-nothing-deleted-shows-no-celebration", in: appearance)
    }
  }

  /// The reviewed-changing-before-deleting Fixture, on which the Stand-ins
  /// fail to delete the two shots, as iOS may.
  @MainActor
  func testCouldNotDeleteShowsNoCelebration() {
    let app = launchedOnTheReviewedPhotoGroups(
      fixture: "reviewed-changing-before-deleting", answeringTheDeletion: "fails")
    app.confirmTheDeletion()

    app.answer(app.standInsQuestion(toDelete: 2), with: "Delete")

    app.assertTheDeletionCameTo("Could Not Delete")
    XCTAssertTrue(
      app.deletionResult.staticTexts[
        "The operation couldn’t be completed. (Stand-ins: the library is busy.)"
      ].exists)
    assertTheLine(
      "Photos changed since your review, so 1 group came back for review.",
      liesUnder: app.deletionResult.staticTexts["Your reviews are kept."], in: app)
    inLightAndDark { appearance in
      assertShowsNoBurst(on: app.deletionResult, in: appearance)
      screenshot("1115-could-not-delete-shows-no-celebration", in: appearance)
    }
  }

  /// The reviewed-all-changing-before-deleting Fixture: right before
  /// deleting, the app finds a Photo of each reviewed Photo Group changed,
  /// and both come back for review, so the Stand-ins ask nothing.
  @MainActor
  func testNothingToDeleteShowsNoCelebration() {
    let app = launchedOnTheReviewedPhotoGroups(fixture: "reviewed-all-changing-before-deleting")

    app.confirmTheDeletion()

    app.assertTheDeletionCameTo("Nothing to Delete")
    XCTAssertFalse(app.standInsQuestionToDelete.exists)
    assertTheLine(
      "Photos changed since your review, so 2 groups came back for review.",
      liesUnder: app.deletionResult.staticTexts["Nothing to Delete"], in: app)
    inLightAndDark { appearance in
      assertShowsNoBurst(on: app.deletionResult, in: appearance)
      screenshot("1116-nothing-to-delete-shows-no-celebration", in: appearance)
    }
  }

  /// Asserts that the Deletion came to its Celebration: the count given,
  /// over the words given, in the one element that VoiceOver reads, as "4
  /// Photos Deleted", the count taller than the words, as large numbers
  /// are; and "They are in Recently Deleted in Photos." under it. Returns
  /// that element, the Celebration (`celebrationOfTheDeletion(_:)`).
  @MainActor
  private func assertTheCelebration(
    count: String, words: String, in app: XCUIApplication, file: StaticString = #filePath,
    line: UInt = #line
  ) -> XCUIElement {
    let countInWords = "\(count) \(words)"
    app.assertTheDeletionCameTo(countInWords, file: file, line: line)
    let celebration = app.celebrationOfTheDeletion(countInWords)
    let frame = celebration.frame
    let (shownCount, shownWords) = (
      app.deletionResult.staticTexts[count], app.deletionResult.staticTexts[words]
    )
    XCTAssertTrue(shownCount.exists, "no count “\(count)”", file: file, line: line)
    XCTAssertTrue(shownWords.exists, "no “\(words)”", file: file, line: line)
    XCTAssertTrue(
      frame.contains(shownCount.frame) && frame.contains(shownWords.frame),
      "VoiceOver reads the count and its words apart", file: file, line: line)
    XCTAssertLessThanOrEqual(
      shownCount.frame.maxY, shownWords.frame.minY, "the count is not over its words", file: file,
      line: line)
    XCTAssertGreaterThan(
      shownCount.frame.height, 1.5 * shownWords.frame.height, "the count is not large",
      file: file, line: line)
    let whereTheyAre = app.deletionResult.staticTexts["They are in Recently Deleted in Photos."]
    XCTAssertTrue(
      whereTheyAre.exists, "no “They are in Recently Deleted in Photos.”", file: file, line: line)
    XCTAssertGreaterThanOrEqual(
      whereTheyAre.frame.minY, frame.maxY,
      "“They are in Recently Deleted in Photos.” is not under the Celebration", file: file,
      line: line)
    return celebration
  }

  /// Asserts that what the Deletion came to says the line given, on the
  /// Photo Groups sent back for review, under the element given, the rest of
  /// the result.
  @MainActor
  private func assertTheLine(
    _ text: String, liesUnder rest: XCUIElement, in app: XCUIApplication,
    file: StaticString = #filePath, line: UInt = #line
  ) {
    let sentBack = app.deletionResult.staticTexts[text]
    XCTAssertTrue(sentBack.exists, "no “\(text)”", file: file, line: line)
    XCTAssertTrue(rest.exists, "no \(rest)", file: file, line: line)
    XCTAssertGreaterThanOrEqual(
      sentBack.frame.minY, rest.frame.maxY, "“\(text)” is not under the result", file: file,
      line: line)
  }
}
