/// What a Deletion of the Photos of the reviewed Photo Groups came to
/// (spec 0002, Deletion), as the screen tells the User.
public struct DeletionResult: Sendable, Hashable {
  /// iOS's answer to the request to delete; nil where nothing was left to
  /// delete once the model read the library again, and it asked iOS nothing.
  public let answer: DeletionAnswer?
  /// How many Photos iOS deleted: those the model asked it to delete, where
  /// it deleted them, and none otherwise.
  public let photosDeleted: Int
  /// The reviewed Photo Groups the model left out of the Deletion, since one
  /// of their Photos changed after the User reviewed it, which came back
  /// for review, newest first.
  public let photoGroupsSentBackForReview: [PhotoGroup.ID]

  /// Whether the Deletion surely changed nothing, in the library or in the
  /// app: where the User declined iOS's question, and no Photo Group came
  /// back for review. Then the model reads the library no more, and the
  /// screen closes the Deletion's sheet without saying what it came to.
  /// Where iOS failed, it may have deleted Photos all the same, so the model
  /// reads the library again, and the screen says iOS's reason.
  public var changedNothing: Bool {
    answer == .declined && photoGroupsSentBackForReview.isEmpty
  }

  public init(
    answer: DeletionAnswer?, photosDeleted: Int, photoGroupsSentBackForReview: [PhotoGroup.ID]
  ) {
    self.answer = answer
    self.photosDeleted = photosDeleted
    self.photoGroupsSentBackForReview = photoGroupsSentBackForReview
  }
}
