import Foundation

/// What grouping takes besides the Distances (spec 0002, Grouping and
/// Settings): the similarity threshold, which stays in the range of values
/// it can take, and whether screenshots take part. The time window and the
/// Distance under which two Photos are copies are fixed.
public struct GroupingSettings: Sendable, Hashable {
  /// The values the similarity threshold can take, from the strictest to the
  /// loosest. After a Scan, the app keeps the Distances of every pair at
  /// most the loosest apart, so that any similarity threshold only filters
  /// those.
  public static let similarityThresholds: ClosedRange<Distance> = 0.10...0.30
  /// The Distance under which a Photo is a copy of another, and joins it in
  /// a Photo Group whenever either was taken: the strictest similarity
  /// threshold, so that copies are similar under every one.
  public static let copyThreshold: Distance = similarityThresholds.lowerBound
  /// The time window: how long after a Photo, in seconds, another can be
  /// taken and join it in a Photo Group as a shot of the same moment, 2
  /// minutes.
  public static let timeWindow: TimeInterval = 120

  /// The Distance under which two Photos are similar: one of
  /// `similarityThresholds`.
  @Clamped(GroupingSettings.similarityThresholds) public var similarityThreshold: Distance
  /// Whether screenshots take part in grouping like every other Photo.
  /// Where they do not, as by default, they join no Photo Group.
  public var groupsScreenshots: Bool

  /// How far the similarity threshold lies along `similarityThresholds`,
  /// from 0 at the strictest to 1 at the loosest: what "How similar" on the
  /// Settings screen reads as, in place of the similarity threshold, of which
  /// the Settings show no number (spec 0002, user story 56).
  public var similarityThresholdPosition: Double {
    let thresholds = Self.similarityThresholds
    return Double(
      (similarityThreshold.value - thresholds.lowerBound.value)
        / (thresholds.upperBound.value - thresholds.lowerBound.value))
  }

  /// The settings given, each within its range, by default those of spec
  /// 0002: a similarity threshold of 0.18, and screenshots left out.
  public init(similarityThreshold: Distance = 0.18, groupsScreenshots: Bool = false) {
    self.groupsScreenshots = groupsScreenshots
    self.similarityThreshold = similarityThreshold
  }
}

/// Groups Photos into Photo Groups (spec 0002, Grouping) with the grouping
/// settings, and ranks each one's Photos into its Suggestion with the ranking
/// settings (`Ranking`). It does no I/O.
/// `photoGroups(of:findings:distances:settings:)` takes the findings and the
/// Distances as given, so that tests can give them any they need. The app
/// runs it off the main actor: `keptDistances(of:)` computes the Distances
/// from the Analyses first, as the app does after a Scan and at launch, and
/// the Library Model groups the Photos again from those, and the Analyses it
/// keeps, when a Scan starts and whenever a setting changes.
public enum Grouping {
  /// What the app computes once per Scan, and at launch from the stored
  /// Analyses (spec 0002, Grouping): the Distance of every pair of the
  /// Analyses' Photos at most the loosest similarity threshold apart,
  /// whenever they were taken, which grouping again after a changed setting
  /// only filters. It runs off the caller's actor, since a library of
  /// thousands of Photos takes it a while.
  @concurrent
  public static func keptDistances(of analyses: [Analysis]) async -> KeptDistances {
    KeptDistances(
      pairs: PhotoPair.pairs(
        of: analyses, atMost: GroupingSettings.similarityThresholds.upperBound))
  }

  /// The Photo Groups of the Photos, from the Distances of their pairs,
  /// grouped with the grouping settings given, each with its Suggestion,
  /// ranked with the ranking settings given from its Photos and their
  /// findings, given by Photo. The Photos with findings take part, those
  /// without, which have no Analysis, take none, and neither do screenshots,
  /// unless the settings group them. The same Photos and Distances give the
  /// same Photo Groups, in whatever order they come.
  ///
  /// A link joins two Photos that take part: closer than
  /// `GroupingSettings.copyThreshold`, as copies, whenever they were taken;
  /// or closer than the similarity threshold, and taken at most
  /// `GroupingSettings.timeWindow` seconds apart. A Distance at a threshold
  /// is not under it. Each Photo starts alone, and the links are gone through
  /// once, closest first, and of links as close, by their Photos in creation
  /// order, then by identifier: a link merges the Photo Groups of its two
  /// Photos where every Photo of one is similar to every Photo of the other,
  /// and otherwise joins nothing. So a chain of Photos, each similar to the
  /// next, splits where its ends are not similar, and a Photo is in one
  /// Photo Group at most. A Photo alone forms none.
  ///
  /// The Photo Groups come newest first, by the creation date of each one's
  /// newest Photo, and its Photos newest first; of two taken at once, the
  /// one of the lesser identifier first.
  public static func photoGroups(
    of photos: [Photo], findings: [Photo.ID: Analysis.Findings], distances: KeptDistances,
    settings: Settings
  ) -> [PhotoGroup] {
    let grouping = settings.grouping
    let takingPart = PhotosTakingPart(
      photos, findings: findings, groupsScreenshots: grouping.groupsScreenshots)
    var similar = SimilarPairs(of: takingPart.photos.count)
    var links: [Link] = []
    for pair in distances.pairs {
      // A copy lies under the strictest similarity threshold, and so is
      // similar under every one.
      guard pair.distance < grouping.similarityThreshold,
        let (first, second) = takingPart.positions(of: pair)
      else { continue }
      similar.insert(first, second)
      let apart = takingPart.photos[second].photo.creationDate.timeIntervalSince(
        takingPart.photos[first].photo.creationDate)
      if pair.distance < GroupingSettings.copyThreshold || apart <= GroupingSettings.timeWindow {
        links.append(Link(distance: pair.distance, first: first, second: second))
      }
    }
    var members = takingPart.photos.indices.map { [$0] }
    var photoGroupOf = Array(takingPart.photos.indices)
    for link in links.sorted() {
      let (one, other) = (photoGroupOf[link.first], photoGroupOf[link.second])
      guard one != other,
        members[one].allSatisfy({ photo in
          members[other].allSatisfy { similar.contains(photo, $0) }
        })
      else { continue }
      let (into, from) = members[one].count >= members[other].count ? (one, other) : (other, one)
      for position in members[from] { photoGroupOf[position] = into }
      members[into] += members[from]
      members[from] = []
    }
    return
      members
      .filter { $0.count > 1 }
      .map { positions in
        PhotoGroup(
          photos: positions.map { takingPart.photos[$0] }, rankingSettings: settings.ranking)
      }
      .sorted { Photo.newestFirst($0.photos[0], $1.photos[0]) }
  }
}

extension Grouping {
  /// A link between two Photos that take part, by their positions in
  /// creation order, the earlier first. Links come closest first, and of
  /// links as close, by their earlier Photo, then by their later one.
  struct Link: Comparable {
    let distance: Distance
    let first: Int
    let second: Int

    static func < (one: Link, other: Link) -> Bool {
      (one.distance, one.first, one.second) < (other.distance, other.first, other.second)
    }
  }

  /// The pairs of Photos that take part that are similar, by their positions.
  struct SimilarPairs {
    private let count: Int
    private var pairs: Set<Int> = []

    /// None yet, of as many Photos as given.
    init(of count: Int) {
      self.count = count
    }

    mutating func insert(_ first: Int, _ second: Int) {
      pairs.insert(key(first, second))
    }

    /// Whether the two Photos are similar, in whichever order they come.
    func contains(_ first: Int, _ second: Int) -> Bool {
      pairs.contains(key(first, second))
    }

    private func key(_ first: Int, _ second: Int) -> Int {
      min(first, second) * count + max(first, second)
    }
  }
}

extension Grouping {
  /// The Photos that take part in grouping, each with its findings, in
  /// creation order, and of those taken at once by identifier, whatever the
  /// order they were given in: every Photo given with the findings of an
  /// Analysis, but screenshots only where they are grouped.
  struct PhotosTakingPart {
    /// The Photos that take part, with their findings.
    let photos: [AnalyzedPhoto]
    /// Their positions in `photos`, by their identifiers.
    private let positions: [Photo.ID: Int]

    init(_ photos: [Photo], findings: [Photo.ID: Analysis.Findings], groupsScreenshots: Bool) {
      let takingPart = photos.compactMap { photo -> AnalyzedPhoto? in
        guard groupsScreenshots || !photo.isScreenshot, let findings = findings[photo.id] else {
          return nil
        }
        return AnalyzedPhoto(photo, findings: findings)
      }
      self.photos = Dictionary(
        takingPart.map { ($0.photo.id, $0) }, uniquingKeysWith: { first, _ in first }
      )
      .values.sorted { Photo.inCreationOrder($0.photo, $1.photo) }
      positions = Dictionary(
        uniqueKeysWithValues: self.photos.enumerated().map { ($1.photo.id, $0) })
    }

    /// The positions of the pair's two Photos, the earlier first, where both
    /// take part and are two; nil otherwise.
    func positions(of pair: PhotoPair) -> (Int, Int)? {
      guard let first = positions[pair.first], let second = positions[pair.second],
        first != second
      else { return nil }
      return (min(first, second), max(first, second))
    }
  }
}

extension Photo {
  /// Whether the first Photo comes before the second in creation order: it
  /// was taken earlier, or, taken at once, its identifier is the lesser.
  static func inCreationOrder(_ first: Photo, _ second: Photo) -> Bool {
    guard first.creationDate == second.creationDate else {
      return first.creationDate < second.creationDate
    }
    return first.id < second.id
  }

  /// Whether the first Photo comes before the second newest first: it was
  /// taken later, or, taken at once, its identifier is the lesser.
  static func newestFirst(_ first: Photo, _ second: Photo) -> Bool {
    guard first.creationDate == second.creationDate else {
      return first.creationDate > second.creationDate
    }
    return first.id < second.id
  }
}
