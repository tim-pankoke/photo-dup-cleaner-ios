/// What grouping takes besides the Distances (spec 0001, Settings).
public struct GroupingSettings: Sendable, Hashable {
  /// The values the Duplicate threshold can take. After a Scan, the app keeps
  /// the Distances of every pair at most the highest of them apart, so that
  /// any Duplicate threshold only filters those.
  public static let duplicateThresholds: ClosedRange<Distance> = 0...0.5

  /// The Distance under which a pair of Photos counts as the same picture,
  /// and joins them in a Duplicate Cluster.
  public var duplicateThreshold: Distance

  public init(duplicateThreshold: Distance = 0.10) {
    self.duplicateThreshold = duplicateThreshold
  }
}

/// Groups Photos into Clusters (spec 0001, Grouping). It does no I/O.
/// `clusters(of:distances:settings:)` takes the Distances as given, so that
/// tests can give it any they need. The app runs it off the main actor:
/// `distancesAndClusters(of:from:settings:)` computes the Distances from the
/// Analyses first, as the app does after a Scan and at launch, and
/// `clustersGroupedAgain(of:distances:settings:)` groups the Photos again
/// from Distances computed before, as the app does when a Scan starts.
public enum Grouping {
  /// What the app computes once per Scan, and at launch from the stored
  /// Analyses (spec 0001, Distances): the Distances of every pair of the
  /// Analyses' Photos at most the highest Duplicate threshold apart, which
  /// grouping again after a changed setting only filters, and the Clusters
  /// of the Photos grouped from them with the settings given. It runs off
  /// the caller's actor, since a library of thousands of Photos takes it a
  /// while.
  @concurrent
  public static func distancesAndClusters(
    of photos: [Photo], from analyses: [Analysis], settings: GroupingSettings
  ) async -> (distances: [PhotoPair], clusters: [Cluster]) {
    let distances = PhotoPair.pairs(
      of: analyses, atMost: GroupingSettings.duplicateThresholds.upperBound)
    return (distances, clusters(of: photos, distances: distances, settings: settings))
  }

  /// The Clusters of the Photos from Distances computed before, as
  /// `clusters(of:distances:settings:)` groups them: what the app runs from
  /// the Distances it keeps. It runs off the caller's actor, since the more
  /// pairs it keeps, the longer it takes, and a library whose Photos lie
  /// close to many others keeps many.
  @concurrent
  public static func clustersGroupedAgain(
    of photos: [Photo], distances: [PhotoPair], settings: GroupingSettings
  ) async -> [Cluster] {
    clusters(of: photos, distances: distances, settings: settings)
  }

  /// The Clusters of the Photos, given in creation order as the library hands
  /// them out, from the Distances of their pairs: every pair under the
  /// Duplicate threshold joins its two Photos, and the Photos joined,
  /// directly or through others, form a Cluster, found by union-find. A
  /// Photo joined to none forms none. A pair of a Photo not given joins
  /// nothing.
  ///
  /// The Clusters come newest first, by the creation date of each one's
  /// earliest Photo, and of two as old, the one whose earliest Photo the
  /// library hands out later first.
  public static func clusters(
    of photos: [Photo], distances: [PhotoPair], settings: GroupingSettings
  ) -> [Cluster] {
    let positions = Dictionary(
      photos.indices.map { (photos[$0].id, $0) }, uniquingKeysWith: { first, _ in first })
    var joined = UnionFind(count: photos.count)
    for pair in distances where pair.distance < settings.duplicateThreshold {
      guard let first = positions[pair.first], let second = positions[pair.second] else {
        continue
      }
      joined.join(first, second)
    }
    // Each Cluster as the positions of its Photos, which come in order.
    let clusters = Dictionary(grouping: photos.indices, by: { joined.root(of: $0) }).values
      .filter { $0.count > 1 }
      .sorted { first, second in
        let (firstEarliest, secondEarliest) = (photos[first[0]], photos[second[0]])
        guard firstEarliest.creationDate == secondEarliest.creationDate else {
          return firstEarliest.creationDate > secondEarliest.creationDate
        }
        return first[0] > second[0]
      }
    return clusters.map { Cluster(photos: $0.map { photos[$0] }, tier: .duplicate) }
  }
}

/// Which of the positions from 0 up to a count `join` has joined, directly
/// or through others: union-find, as a forest of trees, one per bunch of
/// positions joined, with paths halved and the smaller tree hung under the
/// larger.
private struct UnionFind {
  private var parents: [Int]
  private var sizes: [Int]

  init(count: Int) {
    parents = Array(0..<count)
    sizes = Array(repeating: 1, count: count)
  }

  /// The position at the root of the tree of the one given, which every
  /// position joined to it shares.
  mutating func root(of position: Int) -> Int {
    var position = position
    while parents[position] != position {
      parents[position] = parents[parents[position]]
      position = parents[position]
    }
    return position
  }

  /// Joins the two positions, and with them every position joined to either.
  mutating func join(_ first: Int, _ second: Int) {
    var larger = root(of: first)
    var smaller = root(of: second)
    guard larger != smaller else { return }
    if sizes[larger] < sizes[smaller] { swap(&larger, &smaller) }
    parents[smaller] = larger
    sizes[larger] += sizes[smaller]
  }
}
