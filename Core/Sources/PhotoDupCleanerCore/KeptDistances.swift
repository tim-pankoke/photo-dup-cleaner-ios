/// The Distances the app keeps of the Photos it grouped, every pair at most
/// the loosest similarity threshold apart, which grouping them again after a
/// changed setting only filters (spec 0002, Grouping).
/// Grouping takes the findings of the Photos' Analyses beside them, which
/// the Library Model keeps with those Analyses.
public struct KeptDistances: Sendable {
  /// The Distances, of each pair of the Photos once.
  public let pairs: [PhotoPair]

  /// The pairs given; none, as before the app has grouped.
  public init(pairs: [PhotoPair] = []) {
    self.pairs = pairs
  }
}
