import Foundation

/// Where the Library Model keeps the Photos that the last complete Scan, and
/// each Check since, could not analyze, each with its modification date as
/// it was then, so that they outlive the app: a Check leaves them to the
/// next Scan as long as they are as they were then, rather than trying them
/// again each time the app opens (spec 0001, story 17).
public protocol PhotosNotAnalyzedStore: Sendable {
  /// The Photos kept, by their identifiers, each with its modification date
  /// as it was when it could not be analyzed; none where none are kept, as
  /// in a store of a version that kept none.
  func photosNotAnalyzed() async throws -> [Photo.ID: Date]

  /// Keeps the Photos given, in place of every one kept before.
  func save(photosNotAnalyzed: [Photo.ID: Date]) async throws
}
