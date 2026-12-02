import Foundation

/// Two Photos, and how far apart they lie: in what they show, their
/// Distance, and in time, their time gap. A pair of a Photo Group's Photos
/// (`PhotoGroup.pairsWithTimeGaps`), or a Near Miss
/// (`Grouping.photoGroupsAndNearMisses`).
///
/// Unlike a `PhotoPair`, which holds the identifiers of two Photos for the
/// Distances the app keeps of the library, it holds the Photos themselves,
/// whose thumbnails the screens show and whose creation dates give the time
/// gap. Wrapping a `PhotoPair` would hold each identifier twice.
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
  /// its Photo Group, and no other Near Miss, holds both.
  public var id: [Photo.ID] {
    [earlier.id, later.id]
  }
}
