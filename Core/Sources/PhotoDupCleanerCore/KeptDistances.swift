/// The Distances the app keeps of the Photos it grouped, which grouping them
/// again after a changed setting only filters (spec 0001, Distances), with
/// the findings of the Analyses they were computed from: their feature
/// prints, which give each Cluster the Distances of its pairs and so its
/// largest Distance, and what ranks a Cluster's Photos into its Suggestion.
/// A Photo without findings takes no part in grouping.
public struct KeptDistances: Sendable {
  /// The Distances, of each pair of the Photos once.
  public let pairs: [PhotoPair]
  /// The findings of the Photos' Analyses, by their identifiers.
  public let findings: [Photo.ID: Analysis.Findings]

  /// The pairs given, and the findings given; none of either, as before the
  /// app has grouped.
  public init(pairs: [PhotoPair] = [], findings: [Photo.ID: Analysis.Findings] = [:]) {
    self.pairs = pairs
    self.findings = findings
  }
}
