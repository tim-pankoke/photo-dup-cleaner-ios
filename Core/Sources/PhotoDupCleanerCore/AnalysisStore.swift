/// Where a Scan keeps its Analyses, keyed by the Photo's identifier, so that
/// they outlive the app.
public protocol AnalysisStore: Sendable {
  /// Every Analysis kept, in the order of their Photos' identifiers.
  func analyses() async throws -> [Analysis]

  /// Keeps the Analyses, each in place of any earlier one of its Photo.
  func save(_ analyses: [Analysis]) async throws

  /// Deletes the Analyses of the Photos identified, where it keeps one, and
  /// keeps every other.
  func deleteAnalyses(of photoIDs: Set<Photo.ID>) async throws
}
