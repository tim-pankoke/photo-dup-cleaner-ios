import Foundation

/// The User's own choice of Keepers for one Photo Group, made while seeing
/// exactly its Photos (spec 0001, Decisions), and whether the User reviewed
/// the Photo Group with it (spec 0002, Suggestion and Decisions). It applies
/// to a Photo Group only while the Photo Group holds exactly those Photos,
/// and then takes precedence over its Suggestion; it waits while the Photo
/// Group holds others. Only a Deletion deletes it: one that deletes Photos
/// of its Photo Group, or sends that back for review.
public struct Decision: Sendable, Hashable {
  /// The identifiers of the Photos of the Photo Group when the User made it.
  public let photoIDs: Set<Photo.ID>
  /// The Keepers the User chose among those Photos.
  public let keepers: Set<Photo.ID>
  /// Whether the User reviewed the Photo Group with it, with Done or Keep
  /// All; not where they toggled Keep since, nor in a Decision of spec 0001.
  public let isReviewed: Bool
  /// Of a reviewed Decision, when each of its Photos was last modified as
  /// the User reviewed the Photo Group, by their identifiers, so that a
  /// Deletion finds a Photo modified since, though the app read the library
  /// again meanwhile (spec 0002, Deletion). None in an unreviewed one; a
  /// Deletion takes a Photo it holds no date of as modified.
  public let modificationDatesAsReviewed: [Photo.ID: Date]

  public init(
    photoIDs: Set<Photo.ID>, keepers: Set<Photo.ID>, isReviewed: Bool = false,
    modificationDatesAsReviewed: [Photo.ID: Date] = [:]
  ) {
    self.photoIDs = photoIDs
    self.keepers = keepers
    self.isReviewed = isReviewed
    self.modificationDatesAsReviewed = modificationDatesAsReviewed
  }
}

/// Why a Photo's Keep mark stays when the User toggles it, with its
/// checkmark on the Photo Group screen or in the full-screen view (spec 0001,
/// Decisions; spec 0002, user stories 35 and 36): what a toggle fails with
/// (`PhotoGroup.decisionToggling(_:)`).
public enum KeeperMarkRefusal: Error, Sendable, Hashable {
  /// The Photo is a favorite, which its Photo Group always keeps: the User
  /// unfavorites it in Photos first.
  case favorite
  /// The Photo is its Photo Group's last Keeper: a Photo Group keeps at least
  /// one of its Photos.
  case lastKeeper
}

/// A toggle of Keep that changed a Photo's Keep mark, as the Library Model
/// made it (`LibraryModel.lastKeepMarkToggle`), by which the app pops that
/// Photo's mark with a selection haptic (spec 0006, The Keep mark).
public struct KeepMarkToggle: Sendable, Hashable {
  /// The Photo whose Keep mark the toggle changed.
  public let photo: Photo.ID
  /// How many toggles that changed a Keep mark the model has made since it
  /// was made, this one counted, from 1: so each toggle differs from the
  /// one before it, of the same Photo too.
  public let count: Int
}

/// The User's Decisions, at most one on each set of Photos, which the
/// Library Model applies to the Photo Groups it groups.
struct Decisions {
  /// Each Decision, by the identifiers of its Photos.
  private var byPhotos: [Set<Photo.ID>: Decision] = [:]
  /// Every Photo that some Decision holds.
  private var decidedPhotos: Set<Photo.ID> = []

  /// The Decisions given; of two on the same Photos, the later.
  init(_ decisions: some Sequence<Decision> = []) {
    for decision in decisions {
      insert(decision)
    }
  }

  /// Takes the Decision, in place of any earlier one on the same Photos.
  mutating func insert(_ decision: Decision) {
    byPhotos[decision.photoIDs] = decision
    decidedPhotos.formUnion(decision.photoIDs)
  }

  /// Takes away the Decision on exactly the Photos identified, where there
  /// is one.
  mutating func remove(on photoIDs: Set<Photo.ID>) {
    byPhotos[photoIDs] = nil
    decidedPhotos = Set(byPhotos.keys.joined())
  }

  /// These Decisions, with those given in place of any on the same Photos.
  func merging(_ newer: Decisions) -> Decisions {
    Decisions(Array(byPhotos.values) + Array(newer.byPhotos.values))
  }

  /// The Photo Groups given, each with the Decision that applies to it: the
  /// one on exactly its Photos, where there is one. A Photo Group without one
  /// has changed since its Decision where some Decision holds any of its
  /// Photos.
  ///
  /// Where these are not yet all the User's, as at launch, before the model
  /// has read those the store keeps, a Photo Group that none of these
  /// applies to keeps the Decision it carries, and whether it changed since
  /// one, as the store kept it with the Photo Group
  /// (`keepingThoseTheyCarry`).
  func applied(to photoGroups: [PhotoGroup], keepingThoseTheyCarry: Bool = false)
    -> [PhotoGroup]
  {
    photoGroups.map { photoGroup in
      let photoIDs = Set(photoGroup.id)
      let carried = keepingThoseTheyCarry ? photoGroup : nil
      var decided = photoGroup
      decided.decision = byPhotos[photoIDs] ?? carried?.decision
      decided.hasChangedSinceItsDecision =
        decided.decision == nil
        && (!decidedPhotos.isDisjoint(with: photoIDs)
          || carried?.hasChangedSinceItsDecision == true)
      return decided
    }
  }
}

/// Where the Library Model keeps the User's Decisions, so that they outlive
/// the app and every Scan.
public protocol DecisionStore: Sendable {
  /// Every Decision kept.
  func decisions() async throws -> [Decision]

  /// Keeps the Decision, in place of any earlier one on the same Photos.
  func save(_ decision: Decision) async throws

  /// Deletes the Decision on exactly the Photos of each Photo Group given,
  /// by their identifiers, where it keeps one, and keeps every other, as
  /// once a Deletion deleted Photos of those Photo Groups (spec 0002,
  /// Deletion).
  func deleteDecisions(on photoIDs: [Set<Photo.ID>]) async throws
}

/// Where the Library Model keeps what outlives the app: the Analyses, the
/// User's Decisions, the settings, the order, the Photo Groups, the last
/// Scan's outcome and the Photos not analyzed, as `SwiftDataStore` keeps them
/// all in one store. This is the one list of them: the other comments that
/// speak of all of them name this type.
public typealias LibraryModelStore = AnalysisStore & DecisionStore & SettingsStore
  & PhotoGroupOrderStore & PhotoGroupStore & ScanOutcomeStore & PhotosNotAnalyzedStore
