import Foundation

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
  /// The Distance of each pair of its Photos, in the order of `pairs`.
  private let pairDistances: [Distance]

  /// The Photos given, in creation order, with the feature print of each, in
  /// the same order, from which come the Distances of their pairs.
  init(photos: [Photo], featurePrints: [FeaturePrint], tier: Tier) {
    precondition(
      photos.count == featurePrints.count, "A Photo of a Cluster without its feature print")
    self.photos = photos
    self.tier = tier
    pairDistances = eachPair(of: featurePrints).map { $0.distance(to: $1) }
    largestDistance = pairDistances.max() ?? 0
  }

  /// The identifiers of its Photos, in creation order: no other Cluster holds
  /// any of them.
  public var id: [Photo.ID] {
    photos.map(\.id)
  }

  /// Every pair of its Photos, each once: each Photo with every later one,
  /// in creation order, so that of its Photos a, b and c they are (a, b),
  /// (a, c) and (b, c). A Cluster of n Photos has n × (n − 1) / 2 of them.
  public var pairs: [Pair] {
    zip(eachPair(of: photos), pairDistances).map { photos, distance in
      Pair(first: photos.0, second: photos.1, distance: distance)
    }
  }

  /// Two Photos of a Cluster, the earlier first, with their Distance, from
  /// their feature prints, and their time gap.
  public struct Pair: Sendable, Hashable, Identifiable {
    public let first: Photo
    public let second: Photo
    public let distance: Distance

    /// How long after the first Photo the second was taken, in seconds: 0
    /// for two Photos taken at once.
    public var timeGap: TimeInterval {
      second.creationDate.timeIntervalSince(first.creationDate)
    }

    /// The identifiers of its two Photos, the earlier first: no other pair of
    /// its Cluster holds both.
    public var id: [Photo.ID] {
      [first.id, second.id]
    }
  }
}

/// Every pair of two of the elements, each pair once and in the elements'
/// order: of [a, b, c], (a, b), (a, c) and (b, c). It makes each pair as it
/// is reached, and keeps none.
private func eachPair<Element>(of elements: [Element]) -> some Sequence<(Element, Element)> {
  elements.indices.lazy.flatMap { index in
    elements[(index + 1)...].lazy.map { (elements[index], $0) }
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
