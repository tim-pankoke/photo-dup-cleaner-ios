/// Where the Library Model keeps the Photo Groups as it last grouped them,
/// with what the screens show of them, so that they show at once at the next
/// launch, before the library or any Analysis is read (spec 0002, The
/// Library Model).
public protocol PhotoGroupStore: Sendable {
  /// The Photo Groups kept, in the order they were saved, each without the
  /// User's Decision, which the Decisions kept give it; none where none were
  /// kept, as before the first grouping, or in a store of a version without
  /// them.
  func photoGroups() async throws -> [PhotoGroup]

  /// Keeps the Photo Groups, in place of every one kept before: their Photos
  /// with their dates, pixel sizes and favorite, edited and screenshot
  /// status, and their Suggestions, with their Keepers.
  func save(_ photoGroups: [PhotoGroup]) async throws
}
