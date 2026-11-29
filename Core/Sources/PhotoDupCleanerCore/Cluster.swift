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
  /// The app's proposal for it: its Photos ranked, with each one's score and
  /// components, its Keepers, and the confidence of the choice.
  public let suggestion: Suggestion
  /// The User's Decision that applies to it, which takes precedence over its
  /// Suggestion: the one made while it held exactly its Photos. Nil where
  /// none does, and its Suggestion applies.
  public internal(set) var decision: Decision? {
    didSet {
      keepers =
        decision.map { $0.keepers.union(photos.filter(\.isFavorite).map(\.id)) }
        ?? suggestion.keepers
    }
  }
  /// The Photos it keeps, which the screens mark with the Keeper badge
  /// (`keeps(_:)`): where a Decision applies, the Keepers the User chose, and
  /// every favorite besides, also one marked since; otherwise its
  /// Suggestion's.
  public private(set) var keepers: Set<Photo.ID>
  /// Whether it changed since the User's Decision: some Decision holds some
  /// of its Photos, and none holds exactly its Photos, so that its
  /// Suggestion applies, until the User decides again or it returns to the
  /// Photos of that Decision.
  public internal(set) var hasChangedSinceItsDecision = false
  /// The largest Distance between any two of its Photos, from their feature
  /// prints: of two Photos joined only through others, as the ends of a
  /// chain of shots are, which may show different things, it can lie far
  /// beyond the Distances that join them.
  public let largestDistance: Distance
  /// The Distance of each pair of its Photos, in the order of
  /// `pairsWithTimeGaps`.
  private let pairDistances: [Distance]

  /// The Photos given, in creation order, each with the findings of its
  /// Analysis: from their feature prints come the Distances of their pairs,
  /// and from the Photos and their findings its Suggestion, ranked with the
  /// ranking settings given.
  init(photos: [AnalyzedPhoto], tier: Tier, rankingSettings: RankingSettings) {
    self.photos = photos.map(\.photo)
    self.tier = tier
    pairDistances = eachPair(of: photos.map(\.findings.featurePrint)).map { $0.distance(to: $1) }
    largestDistance = pairDistances.max() ?? 0
    suggestion = Ranking.suggestion(for: photos, settings: rankingSettings)
    keepers = suggestion.keepers
  }

  /// The identifiers of its Photos, in creation order: no other Cluster holds
  /// any of them.
  public var id: [Photo.ID] {
    photos.map(\.id)
  }

  /// Whether it keeps the Photo identified: whether the Photo is one of its
  /// `keepers`, which are its Suggestion's unless a Decision applies. False
  /// for a Photo that is none of its Photos.
  public func keeps(_ photoID: Photo.ID) -> Bool {
    keepers.contains(photoID)
  }

  /// What a toggle of the Keeper mark of the Photo identified makes, as the
  /// User toggles it with a tap on the Cluster screen: the User's Decision
  /// on exactly its Photos, with its `keepers` and the Photo marked, or
  /// unmarked, so that the first toggle where no Decision applies starts
  /// from its Suggestion's. A favorite's mark stays, and so does that of its
  /// last Keeper: the toggle fails with why. Nil where the Photo is none of
  /// its Photos.
  public func decisionToggling(_ photoID: Photo.ID) -> Result<Decision, KeeperMarkRefusal>? {
    guard let photo = photos.first(where: { $0.id == photoID }) else { return nil }
    var keepers = keepers
    if keepers.contains(photoID) {
      guard !photo.isFavorite else { return .failure(.favorite) }
      guard keepers.count > 1 else { return .failure(.lastKeeper) }
      keepers.remove(photoID)
    } else {
      keepers.insert(photoID)
    }
    return .success(Decision(photoIDs: Set(id), keepers: keepers))
  }

  /// Its Photos as its Suggestion ranks them, but its Keepers ahead of the
  /// rest, each in rank order, as the Clusters list shows their thumbnails.
  /// Without a Decision, the Suggestion's Keepers rank first, and so this is
  /// its rank order.
  public var rankedPhotosKeepersFirst: [Suggestion.RankedPhoto] {
    let keepers = keepers
    let ranked = suggestion.rankedPhotos
    return ranked.filter { keepers.contains($0.id) } + ranked.filter { !keepers.contains($0.id) }
  }

  /// Every pair of its Photos, each once, with their Distance and time gap:
  /// each Photo with every later one, in creation order, so that of its
  /// Photos a, b and c they are (a, b), (a, c) and (b, c). A Cluster of n
  /// Photos has n × (n − 1) / 2 of them.
  public var pairsWithTimeGaps: [PairWithTimeGap] {
    zip(eachPair(of: photos), pairDistances).map { photos, distance in
      PairWithTimeGap(earlier: photos.0, later: photos.1, distance: distance)
    }
  }

  /// Two Photos of a Cluster, and how far apart they lie: in what they show,
  /// their Distance, from their feature prints, and in time, their time gap.
  ///
  /// Unlike a `PhotoPair`, which holds the identifiers of two Photos for the
  /// Distances the app keeps of the library, it holds the Photos themselves,
  /// whose thumbnails the Cluster screen shows and whose creation dates give
  /// the time gap. Wrapping a `PhotoPair` would hold each identifier twice.
  public struct PairWithTimeGap: Sendable, Hashable, Identifiable {
    /// The Photo taken first, or of two taken at once, the one first in
    /// creation order.
    public let earlier: Photo
    public let later: Photo
    public let distance: Distance

    /// How long after the earlier Photo the later was taken, in seconds: 0
    /// for two Photos taken at once.
    public var timeGap: TimeInterval {
      later.creationDate.timeIntervalSince(earlier.creationDate)
    }

    /// The identifiers of its two Photos, the earlier first: no other pair of
    /// its Cluster holds both.
    public var id: [Photo.ID] {
      [earlier.id, later.id]
    }
  }
}

extension Sequence<Cluster> {
  /// Of these Clusters, the one that shares the most Photos with the Photos
  /// given, and of two that share as many, the first; nil where none shares
  /// any. No Photo is in two Clusters, so a Cluster of exactly those Photos
  /// shares the most.
  ///
  /// It is the Cluster that the Cluster screen shows, of the Clusters as the
  /// model groups them now, for the Cluster it opened on, so that the screen
  /// follows that Cluster through each grouping since: one that finds one of
  /// its Photos gone, so that the screen shows none that is gone (spec 0001,
  /// user story 15), one that adds a Photo to it, and one that changes its
  /// tier.
  public func sharingTheMostPhotos(with photoIDs: [Photo.ID]) -> Cluster? {
    let photoIDs = Set(photoIDs)
    var most: (cluster: Cluster, shared: Int)?
    for cluster in self {
      let shared = cluster.photos.count { photoIDs.contains($0.id) }
      if shared > (most?.shared ?? 0) { most = (cluster, shared) }
    }
    return most?.cluster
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
