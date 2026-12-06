import Foundation

/// Two or more Photos that the app judges to show the same thing: each is
/// similar to every other, and each was taken within the time window of
/// another of them or is a copy of one (`Grouping`).
public struct PhotoGroup: Sendable, Hashable, Identifiable {
  /// Its Photos, newest first; of those taken at once, the one of the lesser
  /// identifier first.
  public let photos: [Photo]
  /// The app's proposal for it: its Photos ranked, and its Keepers.
  public let suggestion: Suggestion
  /// The User's Decision that applies to it, which takes precedence over its
  /// Suggestion: the one made while it held exactly its Photos. Nil where
  /// none does, and its Suggestion applies.
  public internal(set) var decision: Decision? {
    didSet { keepers = Self.keepers(of: photos, suggestion: suggestion, decision: decision) }
  }
  /// The Photos it keeps, which the screens mark Keep (`keeps(_:)`): where
  /// a Decision applies, the Keepers the User chose, and every favorite
  /// besides, also one marked since; otherwise its Suggestion's.
  public private(set) var keepers: Set<Photo.ID>
  /// Whether it changed since the User's Decision: some Decision holds some
  /// of its Photos, and none holds exactly its Photos, so that its
  /// Suggestion applies, until the User decides again or it returns to the
  /// Photos of that Decision.
  public internal(set) var hasChangedSinceItsDecision = false

  /// The Photos given, each with the findings of its Analysis, from which
  /// comes its Suggestion, ranked with the ranking settings given. They are
  /// ranked in creation order, so that of two that score the same, the
  /// earlier ranks first, as in spec 0001.
  init(photos: [AnalyzedPhoto], rankingSettings: RankingSettings) {
    let inCreationOrder = photos.sorted { Photo.inCreationOrder($0.photo, $1.photo) }
    self.photos = inCreationOrder.map(\.photo).sorted(by: Photo.newestFirst)
    suggestion = Ranking.suggestion(for: inCreationOrder, settings: rankingSettings)
    keepers = suggestion.keepers
  }

  /// The Photo Group of the Photos its Suggestion ranks, with the Decision
  /// that applied to it, and whether it changed since one, as a store keeps
  /// it, so that it shows at launch as it showed, before any Analysis or
  /// Decision is read (`PhotoGroupStore`).
  init(suggestion: Suggestion, decision: Decision?, hasChangedSinceItsDecision: Bool) {
    photos = suggestion.rankedPhotos.map(\.photo).sorted(by: Photo.newestFirst)
    self.suggestion = suggestion
    self.decision = decision
    keepers = Self.keepers(of: photos, suggestion: suggestion, decision: decision)
    self.hasChangedSinceItsDecision = hasChangedSinceItsDecision
  }

  /// The Keepers of the Photos given: the Decision's, with every favorite
  /// besides, where one applies, and otherwise the Suggestion's.
  private static func keepers(
    of photos: [Photo], suggestion: Suggestion, decision: Decision?
  ) -> Set<Photo.ID> {
    decision.map { $0.keepers.union(photos.filter(\.isFavorite).map(\.id)) } ?? suggestion.keepers
  }

  /// The identifiers of its Photos, newest first: no other Photo Group holds
  /// any of them.
  public var id: [Photo.ID] {
    photos.map(\.id)
  }

  /// Its date, as the Photo Groups list shows it: when its newest Photo was
  /// taken, or saved again as a copy, by which the lists order it newest
  /// first, and Most Photos those that hold as many Photos.
  public var date: Date {
    photos[0].creationDate
  }

  /// The Photo identified, where it is one of its Photos, or else its
  /// newest: the Photo that the full-screen view shows of it, which goes on
  /// showing the Photo the User swiped to while the Scan groups again, and
  /// shows its newest once that Photo has left it.
  public func photoOrItsNewest(_ photoID: Photo.ID) -> Photo {
    photos.first { $0.id == photoID } ?? photos[0]
  }

  /// Whether it keeps the Photo identified: whether the Photo is one of its
  /// `keepers`, which are its Suggestion's unless a Decision applies. False
  /// for a Photo that is none of its Photos.
  public func keeps(_ photoID: Photo.ID) -> Bool {
    keepers.contains(photoID)
  }

  /// What a toggle of the Keep mark of the Photo identified makes, as the
  /// User toggles it with its checkmark on the Photo Group screen or in the
  /// full-screen view: the User's Decision on exactly its Photos, with its
  /// `keepers` and the Photo marked, or unmarked, so that the first toggle
  /// where no Decision applies starts from its Suggestion's. The Decision is
  /// unreviewed, so that a Photo Group the User reviewed is to review again
  /// until the next Done. A favorite's mark stays, and so does that of its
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

  /// Whether the User reviewed it: the Decision that applies to it is
  /// reviewed, as Done and Keep All make one. False where its Suggestion
  /// applies, as once its Photos changed since the User reviewed it.
  public var isReviewed: Bool {
    decision?.isReviewed ?? false
  }

  /// The reviewed Decision that Done makes of it: on exactly its Photos,
  /// with its `keepers` as they are, also where the User changed none.
  var decisionConfirmingItsKeepers: Decision {
    reviewedDecision(keeping: keepers)
  }

  /// The reviewed Decision that Keep All makes of it: on exactly its Photos,
  /// whose Keepers are all of them.
  var decisionKeepingAll: Decision {
    reviewedDecision(keeping: Set(id))
  }

  /// A reviewed Decision on exactly its Photos, with the Keepers given, and
  /// when each of its Photos was last modified as the User sees it now.
  private func reviewedDecision(keeping keepers: Set<Photo.ID>) -> Decision {
    Decision(
      photoIDs: Set(id), keepers: keepers, isReviewed: true,
      modificationDatesAsReviewed: Dictionary(
        photos.map { ($0.id, $0.modificationDate) }, uniquingKeysWith: { $1 }))
  }

  /// Whether one of its Photos changed since the User reviewed it, as the
  /// library holds the Photos given now, by their identifiers: one is gone;
  /// one was modified since, in the app or in Photos, as its Decision holds
  /// when each was last modified as reviewed, though the app read the
  /// library again meanwhile; or one it would delete became a favorite. A
  /// Deletion then leaves it out, and it comes back for review (spec 0002,
  /// Deletion).
  func hasChanged(asTheLibraryHolds photosNow: [Photo.ID: Photo]) -> Bool {
    let toDelete = Set(photosToDelete.map(\.id))
    let asReviewed = decision?.modificationDatesAsReviewed ?? [:]
    return photos.contains { photo in
      guard let now = photosNow[photo.id] else { return true }
      return now.modificationDate != asReviewed[photo.id]
        || (toDelete.contains(photo.id) && now.isFavorite)
    }
  }

  /// Its Photos that a Deletion deletes (spec 0002, Deletion), newest first:
  /// where it is reviewed, those that are not its Keepers, never a favorite;
  /// none where it would keep none of its Photos, since a Photo Group keeps
  /// at least one; and none where it is to review.
  var photosToDelete: [Photo] {
    guard isReviewed, photos.contains(where: { keeps($0.id) }) else { return [] }
    return photos.filter { !keeps($0.id) && !$0.isFavorite }
  }

  /// Its Photos as its Suggestion ranks them, but its Keepers ahead of the
  /// rest, each in rank order, as the Photo Groups list shows their
  /// thumbnails. Without a Decision, the Suggestion's Keepers rank first, and
  /// so this is its rank order.
  public var rankedPhotosKeepersFirst: [Suggestion.RankedPhoto] {
    let keepers = keepers
    let ranked = suggestion.rankedPhotos
    return ranked.filter { keepers.contains($0.id) } + ranked.filter { !keepers.contains($0.id) }
  }
}

extension Sequence<PhotoGroup> {
  /// Of these Photo Groups, the one that shares the most Photos with the
  /// Photos given, and of two that share as many, the first; nil where none
  /// shares any. No Photo is in two Photo Groups, so a Photo Group of exactly
  /// those Photos shares the most.
  ///
  /// It is the Photo Group that the Photo Group screen shows, of the
  /// Photo Groups as the model groups them now, for the Photo Group it opened
  /// on, so that the screen follows that Photo Group through each grouping
  /// since: one that finds one of its Photos gone, so that the screen shows
  /// none that is gone (spec 0001, user story 15), one that adds a Photo to
  /// it, and one that takes Photos from it.
  public func sharingTheMostPhotos(with photoIDs: [Photo.ID]) -> PhotoGroup? {
    let photoIDs = Set(photoIDs)
    var most: (photoGroup: PhotoGroup, shared: Int)?
    for photoGroup in self {
      let shared = photoGroup.photos.count { photoIDs.contains($0.id) }
      if shared > (most?.shared ?? 0) { most = (photoGroup, shared) }
    }
    return most?.photoGroup
  }
}
