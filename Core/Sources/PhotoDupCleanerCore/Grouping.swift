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

/// Groups Photos into Clusters (spec 0001, Grouping), and ranks each one's
/// Photos into its Suggestion (`Ranking`). It does no I/O.
/// `clusters(of:findings:distances:settings:ranking:)` takes the findings
/// and the Distances as given, so that tests can give it any they need. The
/// app runs it off the main actor:
/// `distancesAndClusters(of:from:settings:ranking:)` computes the Distances
/// from the Analyses first, as the app does after a Scan and at launch, and
/// the Library Model groups the Photos again from Distances computed before,
/// and the Analyses it keeps, when a Scan starts.
public enum Grouping {
  /// What the app computes once per Scan, and at launch from the stored
  /// Analyses (spec 0001, Distances): the Distances that the widest settings
  /// can need, which grouping again after a changed setting only filters,
  /// and the Clusters of the Photos grouped from them with the settings
  /// given, and ranked with the ranking settings given. It runs off the
  /// caller's actor, since a library of thousands of Photos takes it a
  /// while.
  @concurrent
  public static func distancesAndClusters(
    of photos: [Photo], from analyses: [Analysis], settings: GroupingSettings,
    ranking: RankingSettings
  ) async -> (distances: KeptDistances, clusters: [Cluster]) {
    let findings = Dictionary(
      analyses.map { ($0.photoID, $0.findings) }, uniquingKeysWith: { $1 })
    let distances = keptDistances(of: photos, from: analyses, findings: findings)
    return (
      distances,
      clusters(
        of: photos, findings: findings, distances: distances, settings: settings,
        ranking: ranking)
    )
  }

  /// The Distances that the widest settings can need, each pair once, from
  /// the Analyses and their findings by Photo: of every pair of the
  /// Analyses' Photos at most the highest Duplicate threshold apart, and of
  /// each Photo with its next `neighbourLimit` Photos in creation order taken
  /// within the widest time window of it, at most the highest Similar
  /// threshold and the Near Miss band above it apart. Its next Photos are
  /// counted among every Photo given, those without an Analysis too
  /// (`LineUp`), with screenshots and again without, so that the Distances
  /// serve screenshots grouped or not.
  private static func keptDistances(
    of photos: [Photo], from analyses: [Analysis], findings: [Photo.ID: Analysis.Findings]
  ) -> KeptDistances {
    // With screenshots grouped, and again without.
    let neighbours = [true, false].flatMap { groupsScreenshots in
      PhotoPair.pairs(
        ofNeighboursIn: LineUp(photos, findings: findings, groupsScreenshots: groupsScreenshots),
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
    return KeptDistances(pairs: pairs)
  }

  /// The Clusters of the Photos, given in creation order as the library hands
  /// them out, from the Distances of their pairs, each with its Suggestion,
  /// ranked with the ranking settings given from its Photos and their
  /// findings, given by Photo. The Photos with findings take part, those
  /// without, which have no Analysis, take none, and neither do screenshots,
  /// unless the settings group them.
  ///
  /// A pair joins its two Photos where it lies under the Duplicate
  /// threshold, whenever they were taken; or under the Similar threshold,
  /// where they are neighbours: the later among the `neighbourLimit` Photos
  /// after the earlier, and taken within the time window of it. A Photo
  /// without findings counts among those Photos, a screenshot only
  /// where the settings group them (`LineUp`). The Photos joined, directly
  /// or through others, form a Cluster, found by union-find: a Duplicate
  /// where every pair that joins them lies under the Duplicate threshold,
  /// and Similar otherwise. A Photo joined to none forms none. A pair of a
  /// Photo that takes no part joins nothing. The Distance of each pair of a
  /// Cluster's Photos, and so its largest Distance, comes from the feature
  /// prints.
  ///
  /// The Clusters come newest first, by the creation date of each one's
  /// earliest Photo, and of two as old, the one whose earliest Photo the
  /// library hands out later first.
  public static func clusters(
    of photos: [Photo], findings: [Photo.ID: Analysis.Findings], distances: KeptDistances,
    settings: GroupingSettings, ranking: RankingSettings
  ) -> [Cluster] {
    let lineUp = LineUp(photos, findings: findings, groupsScreenshots: settings.groupsScreenshots)
    let photos = lineUp.photos
    // The positions of the Photos that take part, by their identifiers.
    let positions = Dictionary(
      photos.indices.filter { lineUp.findings[$0] != nil }.map { (photos[$0].id, $0) },
      uniquingKeysWith: { first, _ in first })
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
      Cluster(
        // Every Photo joined takes part, and so has its findings.
        photos: positions.compactMap { lineUp.analyzedPhoto(at: $0) },
        tier: similarRoots.contains(root) ? .similar : .duplicate, ranking: ranking)
    }
  }
}

extension Grouping {
  /// The Photos grouping considers, lined up in creation order as the
  /// library hands them out: every Photo given, but screenshots only where
  /// they are grouped. Of these, the Photos with the findings of an
  /// Analysis take part. Both the Distances the app keeps and the Clusters
  /// count each Photo's neighbours along it, among every Photo considered,
  /// those without findings too: so that which Photos are neighbours depends on the
  /// library and the settings, and not on which Photos a Scan has analyzed.
  struct LineUp {
    /// The Photos, in creation order.
    let photos: [Photo]
    /// The findings of the Analysis of the Photo at each position, with its
    /// feature print; nil where it has none and so takes no part.
    let findings: [Analysis.Findings?]

    /// The Photos given in creation order, with those of the findings given,
    /// which hold those of the Photos with an Analysis.
    init(_ photos: [Photo], findings: [Photo.ID: Analysis.Findings], groupsScreenshots: Bool) {
      self.photos = groupsScreenshots ? photos : photos.filter { !$0.isScreenshot }
      self.findings = self.photos.map { findings[$0.id] }
    }

    /// The Photo at the position, with its findings; nil where it has none
    /// and so takes no part.
    func analyzedPhoto(at position: Int) -> AnalyzedPhoto? {
      findings[position].map { AnalyzedPhoto(photos[position], findings: $0) }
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
