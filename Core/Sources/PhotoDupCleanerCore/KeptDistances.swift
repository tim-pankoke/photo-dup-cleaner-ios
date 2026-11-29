/// The Distances the app keeps of the Photos it grouped, which grouping them
/// again after a changed setting only filters (spec 0001, Distances), with
/// the feature prints they were computed from, which give each Cluster the
/// Distances of its pairs and so its largest Distance. A Photo without a
/// feature print takes no part in grouping.
public struct KeptDistances: Sendable {
  /// The Distances, of each pair of the Photos once.
  public let pairs: [PhotoPair]
  /// The feature prints of the Photos, by their identifiers.
  public let featurePrints: [Photo.ID: FeaturePrint]

  /// The pairs given, and the feature prints given; none of either, as
  /// before the app has grouped.
  public init(pairs: [PhotoPair] = [], featurePrints: [Photo.ID: FeaturePrint] = [:]) {
    self.pairs = pairs
    self.featurePrints = featurePrints
  }
}
