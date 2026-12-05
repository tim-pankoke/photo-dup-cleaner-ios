/// Where the Library Model keeps the Photo Groups as it last showed them,
/// with what the screens show of them, so that they show at once at the next
/// launch, before the library, any Analysis or any Decision is read (spec
/// 0002, The Library Model).
public protocol PhotoGroupStore: Sendable {
  /// The Photo Groups kept, in the order they were saved, as they were
  /// saved; none where none were kept, as before the first grouping, or in a
  /// store of a version without them.
  func photoGroups() async throws -> [PhotoGroup]

  /// Keeps the Photo Groups, in place of every one kept before: their Photos
  /// with their dates, pixel sizes and favorite, edited and screenshot
  /// status, their Suggestions, the User's Decision that applies to each,
  /// and so the Keepers it shows and whether it is reviewed, and whether it
  /// changed since a Decision.
  func save(_ photoGroups: [PhotoGroup]) async throws
}
