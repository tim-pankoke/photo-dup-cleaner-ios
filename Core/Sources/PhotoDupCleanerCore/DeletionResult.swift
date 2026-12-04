/// What a deletion of the Photos of the reviewed Photo Groups came to
/// (spec 0002, Deletion), as the screen tells the User.
public struct DeletionResult: Sendable, Hashable {
  /// iOS's answer to the request to delete; nil where nothing was left to
  /// delete once the model read the library again, and it asked iOS nothing.
  public let answer: DeletionAnswer?
  /// How many Photos iOS deleted: those the model asked it to delete, where
  /// it deleted them, and none otherwise.
  public let photosDeleted: Int
  /// The reviewed Photo Groups the model left out of the deletion, since one
  /// of their Photos changed after the model last read it, which came back
  /// for review, newest first.
  public let photoGroupsSentBackForReview: [PhotoGroup.ID]

  public init(
    answer: DeletionAnswer?, photosDeleted: Int, photoGroupsSentBackForReview: [PhotoGroup.ID]
  ) {
    self.answer = answer
    self.photosDeleted = photosDeleted
    self.photoGroupsSentBackForReview = photoGroupsSentBackForReview
  }
}
