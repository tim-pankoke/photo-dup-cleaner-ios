import Foundation

/// What grouping takes besides the Distances (spec 0001, Settings).
public struct GroupingSettings: Sendable, Hashable {
  /// The values the Duplicate threshold can take. After a Scan, the app keeps
  /// the Distances of every pair at most the highest of them apart, so that
  /// any Duplicate threshold only filters those.
  public static let duplicateThresholds: ClosedRange<Distance> = 0...0.5
  /// The values the Similar threshold can take.
  public static let similarThresholds: ClosedRange<Distance> = 0...1.0
  /// The values the time window can take, in seconds: from 10 seconds to 10
  /// minutes.
  public static let timeWindows: ClosedRange<TimeInterval> = 10...600
  /// How far above the Similar threshold a Near Miss lies at most.
  public static let nearMissBand: Distance = 0.2

  /// How many of the Photos after a Photo in creation order it can join as
  /// Similar, its neighbours: a constant, not a setting.
  public static let neighbourLimit = 20

  /// The Distance under which a pair of Photos counts as the same picture,
  /// and joins them in a Duplicate Cluster.
  public var duplicateThreshold: Distance
  /// The Distance under which a Photo and one of its neighbours taken within
  /// the time window of it join, as Similar unless they lie under the
  /// Duplicate threshold too.
  public var similarThreshold: Distance
  /// How long after a Photo, in seconds, its neighbours can be taken and
  /// still join it as Similar.
  public var timeWindow: TimeInterval
  /// Whether screenshots take part in grouping like every other Photo.
  /// Where they do not, as by default, they join no Cluster and are no
  /// Photo's neighbours.
  public var groupsScreenshots: Bool

  public init(
    duplicateThreshold: Distance = 0.10, similarThreshold: Distance = 0.50,
    timeWindow: TimeInterval = 120, groupsScreenshots: Bool = false
  ) {
    self.duplicateThreshold = duplicateThreshold
    self.similarThreshold = similarThreshold
    self.timeWindow = timeWindow
    self.groupsScreenshots = groupsScreenshots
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
  /// Analyses (spec 0001, Distances): the Distances that the widest settings
  /// can need, which grouping again after a changed setting only filters,
  /// and the Clusters of the Photos grouped from them with the settings
  /// given. It runs off the caller's actor, since a library of thousands of
  /// Photos takes it a while.
  @concurrent
  public static func distancesAndClusters(
    of photos: [Photo], from analyses: [Analysis], settings: GroupingSettings
  ) async -> (distances: KeptDistances, clusters: [Cluster]) {
    let distances = keptDistances(of: photos, from: analyses)
    return (distances, clusters(of: photos, distances: distances, settings: settings))
  }

  /// The Distances that the widest settings can need, each pair once, with
  /// the Analyses' feature prints: of every pair of the Analyses' Photos at
  /// most the highest Duplicate threshold apart, and of each Photo with its
  /// next `neighbourLimit` Photos in creation order taken within the widest
  /// time window of it, at most the highest Similar threshold and the Near
  /// Miss band above it apart. Its next Photos are counted among the Photos
  /// with an Analysis, with screenshots and again without, so that the
  /// Distances serve screenshots grouped or not.
  private static func keptDistances(of photos: [Photo], from analyses: [Analysis])
    -> KeptDistances
  {
    let featurePrints = Dictionary(
      analyses.map { ($0.photoID, $0.findings.featurePrint) }, uniquingKeysWith: { $1 })
    // With screenshots grouped, and again without.
    let neighbours = [true, false].flatMap { groupsScreenshots in
      PhotoPair.pairs(
        ofNeighboursIn: LineUp(
          photos, featurePrints: featurePrints, groupsScreenshots: groupsScreenshots),
        within: GroupingSettings.timeWindows.upperBound,
        atMost: Distance(
          GroupingSettings.similarThresholds.upperBound.value
            + GroupingSettings.nearMissBand.value))
    }
    var pairs = PhotoPair.pairs(
      of: analyses, atMost: GroupingSettings.duplicateThresholds.upperBound)
    var kept = Set(pairs.map(\.photos))
    for pair in neighbours where kept.insert(pair.photos).inserted {
      pairs.append(pair)
    }
    return KeptDistances(pairs: pairs, featurePrints: featurePrints)
  }

  /// The Clusters of the Photos from Distances computed before, as
  /// `clusters(of:distances:settings:)` groups them: what the app runs from
  /// the Distances it keeps. It runs off the caller's actor, since the more
  /// pairs it keeps, the longer it takes, and a library whose Photos lie
  /// close to many others keeps many.
  @concurrent
  public static func clustersGroupedAgain(
    of photos: [Photo], distances: KeptDistances, settings: GroupingSettings
  ) async -> [Cluster] {
    clusters(of: photos, distances: distances, settings: settings)
  }

  /// The Clusters of the Photos, given in creation order as the library hands
  /// them out, from the Distances of their pairs. The Photos with a feature
  /// print take part, those without, which have no Analysis, take none, and
  /// neither do screenshots, unless the settings group them.
  ///
  /// A pair joins its two Photos where it lies under the Duplicate
  /// threshold, whenever they were taken; or under the Similar threshold,
  /// where they are neighbours: the later among the `neighbourLimit` Photos
  /// that take part after the earlier, and taken within the time window of
  /// it. The Photos joined, directly or through others, form a Cluster,
  /// found by union-find: a Duplicate where every pair that joins them lies
  /// under the Duplicate threshold, and Similar otherwise. A Photo joined to
  /// none forms none. A pair of a Photo that takes no part joins nothing.
  /// Each Cluster's largest Distance comes from the feature prints.
  ///
  /// The Clusters come newest first, by the creation date of each one's
  /// earliest Photo, and of two as old, the one whose earliest Photo the
  /// library hands out later first.
  public static func clusters(
    of photos: [Photo], distances: KeptDistances, settings: GroupingSettings
  ) -> [Cluster] {
    let lineUp = LineUp(
      photos, featurePrints: distances.featurePrints,
      groupsScreenshots: settings.groupsScreenshots)
    let photos = lineUp.photos
    let positions = Dictionary(
      photos.indices.map { (photos[$0].id, $0) }, uniquingKeysWith: { first, _ in first })
    var joined = UnionFind(count: photos.count)
    // The positions of the Photos joined by a pair at or above the Duplicate
    // threshold, which makes their Cluster Similar.
    var similar: [Int] = []
    for pair in distances.pairs {
      guard let first = positions[pair.first], let second = positions[pair.second] else {
        continue
      }
      if pair.distance < settings.duplicateThreshold {
        joined.join(first, second)
      } else if pair.distance < settings.similarThreshold,
        lineUp.areNeighbours(first, second, within: settings.timeWindow)
      {
        joined.join(first, second)
        similar.append(first)
      }
    }
    let similarRoots = Set(similar.map { joined.root(of: $0) })
    // Each Cluster as the positions of its Photos, which come in order, by
    // its root.
    let clusters = Dictionary(grouping: photos.indices, by: { joined.root(of: $0) })
      .filter { $0.value.count > 1 }
      .sorted { first, second in
        let (firstEarliest, secondEarliest) = (photos[first.value[0]], photos[second.value[0]])
        guard firstEarliest.creationDate == secondEarliest.creationDate else {
          return firstEarliest.creationDate > secondEarliest.creationDate
        }
        return first.value[0] > second.value[0]
      }
    return clusters.map { root, positions in
      let members = positions.map { photos[$0] }
      return Cluster(
        photos: members, tier: similarRoots.contains(root) ? .similar : .duplicate,
        largestDistance: largestDistance(among: positions.map { lineUp.featurePrints[$0] }))
    }
  }

  /// The largest Distance between any two of the feature prints; 0 where
  /// there are fewer than two.
  private static func largestDistance(among featurePrints: [FeaturePrint]) -> Distance {
    var largest: Distance = 0
    for (index, featurePrint) in featurePrints.enumerated() {
      for other in featurePrints[(index + 1)...] {
        largest = max(largest, featurePrint.distance(to: other))
      }
    }
    return largest
  }
}

extension Grouping {
  /// The Photos that take part in grouping, lined up in creation order as
  /// the library hands them out: those with a feature print, and
  /// screenshots only where they are grouped. Both the Distances the app
  /// keeps and the Clusters count each Photo's neighbours along it.
  struct LineUp {
    /// The Photos, in creation order.
    let photos: [Photo]
    /// The feature print of the Photo at each position.
    let featurePrints: [FeaturePrint]

    /// Those of the Photos given in creation order that take part, with the
    /// feature prints given, which hold those of the Photos with an
    /// Analysis.
    init(_ photos: [Photo], featurePrints: [Photo.ID: FeaturePrint], groupsScreenshots: Bool) {
      var lined: [Photo] = []
      var prints: [FeaturePrint] = []
      for photo in photos where groupsScreenshots || !photo.isScreenshot {
        guard let featurePrint = featurePrints[photo.id] else { continue }
        lined.append(photo)
        prints.append(featurePrint)
      }
      self.photos = lined
      self.featurePrints = prints
    }

    /// Whether the Photos at the two positions are neighbours: the later one
    /// among the `GroupingSettings.neighbourLimit` Photos after the earlier
    /// one, and taken within `window` seconds of it. Since the Photos come in
    /// creation order, no Photo after one that is no neighbour of the
    /// earlier is either.
    func areNeighbours(_ first: Int, _ second: Int, within window: TimeInterval) -> Bool {
      let (earlier, later) = (min(first, second), max(first, second))
      return later - earlier <= GroupingSettings.neighbourLimit
        && photos[later].creationDate.timeIntervalSince(photos[earlier].creationDate) <= window
    }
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
