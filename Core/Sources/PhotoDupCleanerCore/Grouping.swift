import Foundation

/// What grouping takes besides the Distances (spec 0001, Settings). Each
/// setting stays in the range of values it can take, and the Duplicate
/// threshold never lies above the Similar threshold: a value beyond its
/// range takes the nearest within it, and a threshold moved past the other
/// takes the other with it, so that the two tiers stay in order.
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
  /// How many Near Misses grouping finds at most: the closest.
  public static let nearMissLimit = 200

  /// How many of the Photos after a Photo in creation order it can join as
  /// Similar, its neighbours: a constant, not a setting.
  public static let neighbourLimit = 20

  /// The Distance under which a pair of Photos counts as the same picture,
  /// and joins them in a Duplicate Cluster: one of `duplicateThresholds`.
  /// Raised above the Similar threshold, it raises that too.
  public var duplicateThreshold: Distance {
    didSet {
      duplicateThreshold = duplicateThreshold.clamped(to: Self.duplicateThresholds)
      if similarThreshold < duplicateThreshold { similarThreshold = duplicateThreshold }
    }
  }
  /// The Distance under which a Photo and one of its neighbours taken within
  /// the time window of it join, as Similar unless they lie under the
  /// Duplicate threshold too: one of `similarThresholds`. Lowered below the
  /// Duplicate threshold, it lowers that too.
  public var similarThreshold: Distance {
    didSet {
      similarThreshold = similarThreshold.clamped(to: Self.similarThresholds)
      if duplicateThreshold > similarThreshold { duplicateThreshold = similarThreshold }
    }
  }
  /// How long after a Photo, in seconds, its neighbours can be taken and
  /// still join it as Similar: one of `timeWindows`.
  public var timeWindow: TimeInterval {
    didSet { timeWindow = timeWindow.clamped(to: Self.timeWindows) }
  }
  /// Whether screenshots take part in grouping like every other Photo.
  /// Where they do not, as by default, they join no Cluster and are no
  /// Photo's neighbours.
  public var groupsScreenshots: Bool

  /// The settings given, each within its range, by default those of spec
  /// 0001. Where the Duplicate threshold given lies above the Similar
  /// threshold given, the Similar threshold is raised to it.
  public init(
    duplicateThreshold: Distance = 0.10, similarThreshold: Distance = 0.50,
    timeWindow: TimeInterval = 120, groupsScreenshots: Bool = false
  ) {
    let duplicateThreshold = duplicateThreshold.clamped(to: Self.duplicateThresholds)
    self.duplicateThreshold = duplicateThreshold
    self.similarThreshold = max(
      similarThreshold.clamped(to: Self.similarThresholds), duplicateThreshold)
    self.timeWindow = timeWindow.clamped(to: Self.timeWindows)
    self.groupsScreenshots = groupsScreenshots
  }
}

/// What grouping Photos with one set of settings finds: their Clusters, and
/// their Near Misses (`Grouping.clustersAndNearMisses`).
public struct ClustersAndNearMisses: Sendable, Hashable {
  public let clusters: [Cluster]
  public let nearMisses: [PairWithTimeGap]
}

/// Groups Photos into Clusters (spec 0001, Grouping) with the grouping
/// settings, ranks each one's Photos into its Suggestion with the ranking
/// settings (`Ranking`), and finds their Near Misses. It does no I/O.
/// `clustersAndNearMisses(of:findings:distances:settings:)` takes the
/// findings and the Distances as given, so that tests can give them any they
/// need. The app runs it off the main actor: `keptDistances(of:from:)`
/// computes the Distances from the Analyses first, as the app does after a
/// Scan and at launch, and the Library Model groups the Photos again from
/// those, and the Analyses it keeps, when a Scan starts and whenever a
/// setting changes.
public enum Grouping {
  /// What the app computes once per Scan, and at launch from the stored
  /// Analyses (spec 0001, Distances): the Distances that the widest settings
  /// can need, which grouping again after a changed setting only filters.
  /// It runs off the caller's actor, since a library of thousands of Photos
  /// takes it a while.
  @concurrent
  public static func keptDistances(of photos: [Photo], from analyses: [Analysis]) async
    -> KeptDistances
  {
    keptDistances(
      of: photos, from: analyses,
      findings: Dictionary(analyses.map { ($0.photoID, $0.findings) }, uniquingKeysWith: { $1 }))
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
  /// them out, from the Distances of their pairs, grouped with the grouping
  /// settings given, each with its Suggestion, ranked with the ranking
  /// settings given from its Photos and their findings, given by Photo; and
  /// their Near Misses. The Photos with findings take part, those without,
  /// which have no Analysis, take none, and neither do screenshots, unless
  /// the settings group them. What the Clusters are, and the Near Misses,
  /// `clusters(in:distances:settings:)` and
  /// `nearMisses(in:distances:settings:)` say.
  public static func clustersAndNearMisses(
    of photos: [Photo], findings: [Photo.ID: Analysis.Findings], distances: KeptDistances,
    settings: Settings
  ) -> ClustersAndNearMisses {
    let lineUp = LineUp(
      photos, findings: findings, groupsScreenshots: settings.grouping.groupsScreenshots)
    return ClustersAndNearMisses(
      clusters: clusters(in: lineUp, distances: distances, settings: settings),
      nearMisses: nearMisses(in: lineUp, distances: distances, settings: settings.grouping))
  }

  /// The Clusters of the Photos lined up, from the Distances of their pairs,
  /// grouped with the grouping settings given, which lined them up, each
  /// with its Suggestion, ranked with the ranking settings given.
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
  private static func clusters(
    in lineUp: LineUp, distances: KeptDistances, settings: Settings
  ) -> [Cluster] {
    let grouping = settings.grouping
    let photos = lineUp.photos
    var joined = UnionFind(count: photos.count)
    // The positions of the Photos joined by a pair at or above the Duplicate
    // threshold, which makes their Cluster Similar.
    var similar: [Int] = []
    for pair in distances.pairs {
      guard let (first, second) = lineUp.positions(of: pair) else { continue }
      if pair.distance < grouping.duplicateThreshold {
        joined.join(first, second)
      } else if pair.distance < grouping.similarThreshold,
        lineUp.areNeighbours(first, second, within: grouping.timeWindow)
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
        tier: similarRoots.contains(root) ? .similar : .duplicate,
        rankingSettings: settings.ranking)
    }
  }

  /// The Near Misses of the Photos lined up, from the Distances of their
  /// pairs, with the grouping settings given, which lined them up: the pairs
  /// of neighbours that lie at least the Similar threshold apart, and so join
  /// no Cluster as Similar, and at most `GroupingSettings.nearMissBand` above
  /// it, so that a Similar threshold looser by that much would join them.
  /// Which Photos take part, and which are neighbours, is as for
  /// `clusters(in:distances:settings:)`.
  ///
  /// They come closest first, at most `GroupingSettings.nearMissLimit` of
  /// them, and of two as close, the one whose earlier Photo comes first in
  /// creation order first, and then whose later one does. The Distance of
  /// each is the one given, which decided that it is a Near Miss.
  private static func nearMisses(
    in lineUp: LineUp, distances: KeptDistances, settings: GroupingSettings
  ) -> [PairWithTimeGap] {
    let band =
      settings
      .similarThreshold...Distance(
        settings.similarThreshold.value + GroupingSettings.nearMissBand.value)
    // The positions of each Near Miss's Photos, the earlier first.
    let nearMisses = distances.pairs.compactMap { pair -> (Int, Int, Distance)? in
      guard band.contains(pair.distance), let (first, second) = lineUp.positions(of: pair),
        lineUp.areNeighbours(first, second, within: settings.timeWindow)
      else { return nil }
      return (min(first, second), max(first, second), pair.distance)
    }
    return nearMisses.sorted { first, second in
      (first.2, first.0, first.1) < (second.2, second.0, second.1)
    }
    .prefix(GroupingSettings.nearMissLimit)
    .map { earlier, later, distance in
      PairWithTimeGap(
        earlier: lineUp.photos[earlier], later: lineUp.photos[later], distance: distance)
    }
  }
}

extension Grouping {
  /// The Photos grouping considers, lined up in creation order as the
  /// library hands them out: every Photo given, but screenshots only where
  /// they are grouped. Of these, the Photos with the findings of an
  /// Analysis take part. Both the Distances the app keeps and the Clusters
  /// count each Photo's neighbours along it, among every Photo considered,
  /// those without findings too: so that which Photos are neighbours
  /// depends on the library and the settings, and not on which Photos a
  /// Scan has analyzed.
  struct LineUp {
    /// The Photos, in creation order.
    let photos: [Photo]
    /// The findings of the Analysis of the Photo at each position, with its
    /// feature print; nil where it has none and so takes no part.
    let findings: [Analysis.Findings?]
    /// The positions of the Photos that take part, by their identifiers.
    private let positions: [Photo.ID: Int]

    /// The Photos given in creation order, with those of the findings given,
    /// which hold those of the Photos with an Analysis.
    init(_ photos: [Photo], findings: [Photo.ID: Analysis.Findings], groupsScreenshots: Bool) {
      let photos = groupsScreenshots ? photos : photos.filter { !$0.isScreenshot }
      let findings = photos.map { findings[$0.id] }
      self.photos = photos
      self.findings = findings
      positions = Dictionary(
        photos.indices.filter { findings[$0] != nil }.map { (photos[$0].id, $0) },
        uniquingKeysWith: { first, _ in first })
    }

    /// The positions of the pair's two Photos, in the pair's order, where
    /// both take part; nil where either takes none.
    func positions(of pair: PhotoPair) -> (Int, Int)? {
      guard let first = positions[pair.first], let second = positions[pair.second] else {
        return nil
      }
      return (first, second)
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
