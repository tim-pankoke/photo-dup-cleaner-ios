/// Two or more Photos that the app judges to show the same thing: Photos
/// joined by pairs close enough, directly or through others of them
/// (`Grouping`).
public struct Cluster: Sendable, Hashable, Identifiable {
  /// How close together a Cluster's Photos lie: the tiers, closest first.
  public enum Tier: Sendable, Hashable, CaseIterable {
    /// Every pair of its Photos that joins them lies under the Duplicate
    /// threshold: they count as the same picture.
    case duplicate
    /// At least one pair of its Photos that joins them lies at or above the
    /// Duplicate threshold: two Photos taken close together in time, under
    /// the Similar threshold, as the shots of a series of one moment are.
    case similar
  }

  /// Its Photos, in creation order.
  public let photos: [Photo]
  public let tier: Tier
  /// The largest Distance between any two of its Photos, from their feature
  /// prints: of two Photos joined only through others, as the ends of a
  /// chain of shots are, which may show different things, it can lie far
  /// beyond the Distances that join them.
  public let largestDistance: Distance

  /// The identifiers of its Photos, in creation order: no other Cluster holds
  /// any of them.
  public var id: [Photo.ID] {
    photos.map(\.id)
  }
}

/// Which Clusters the Clusters screen lists: those of every tier, or of one
/// tier alone.
public enum TierFilter: Sendable, Hashable, CaseIterable {
  case all
  case only(Cluster.Tier)

  /// Every tier first, and then each tier alone, closest first.
  public static var allCases: [TierFilter] {
    [.all] + Cluster.Tier.allCases.map(TierFilter.only)
  }

  /// Whether the screen lists the Cluster under this filter.
  public func lists(_ cluster: Cluster) -> Bool {
    guard case .only(let tier) = self else { return true }
    return cluster.tier == tier
  }
}
