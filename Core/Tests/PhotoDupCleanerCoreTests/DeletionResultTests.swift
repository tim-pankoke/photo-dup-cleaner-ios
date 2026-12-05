import PhotoDupCleanerCore
import Testing

// Whether a Deletion surely changed nothing (spec 0002, Deletion): then the
// Library Model reads the library no more, and the screen closes the
// Deletion's sheet without saying what it came to.

@Test func aDeletionTheUserDeclinedWhereNoPhotoGroupCameBackForReviewChangedNothing() {
  let declined = DeletionResult(
    answer: .declined, photosDeleted: 0, photoGroupsSentBackForReview: [])

  #expect(declined.changedNothing)
}

@Test func aDeletionTheUserDeclinedWhereAPhotoGroupCameBackForReviewChangedThat() {
  let declined = DeletionResult(
    answer: .declined, photosDeleted: 0, photoGroupsSentBackForReview: [["a", "b"]])

  #expect(!declined.changedNothing)
}

/// Deleted, or failed, where iOS may have deleted some all the same.
@Test(arguments: [DeletionAnswer.deleted, .failed(reason: "Busy")] as [DeletionAnswer?])
func aDeletionIOSDidNotDeclineMayHaveChangedSomething(_ answer: DeletionAnswer?) {
  let result = DeletionResult(
    answer: answer, photosDeleted: answer == .deleted ? 2 : 0, photoGroupsSentBackForReview: [])

  #expect(!result.changedNothing)
}

@Test func aDeletionThatFoundNothingLeftToDeleteChangedThePhotoGroupsItSentBackForReview() {
  let nothingLeft = DeletionResult(
    answer: nil, photosDeleted: 0, photoGroupsSentBackForReview: [["a", "b"]])

  #expect(!nothingLeft.changedNothing)
}
