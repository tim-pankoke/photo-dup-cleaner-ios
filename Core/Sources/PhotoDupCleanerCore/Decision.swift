/// The User's own choice of Keepers for one Cluster, made while seeing
/// exactly its Photos (spec 0001, Decisions). It applies to a Cluster only
/// while the Cluster holds exactly those Photos, and then takes precedence
/// over its Suggestion; it waits, and is never deleted, while the Cluster
/// holds others.
public struct Decision: Sendable, Hashable {
  /// The identifiers of the Photos of the Cluster when the User made it.
  public let photoIDs: Set<Photo.ID>
  /// The Keepers the User chose among those Photos.
  public let keepers: Set<Photo.ID>

  public init(photoIDs: Set<Photo.ID>, keepers: Set<Photo.ID>) {
    self.photoIDs = photoIDs
    self.keepers = keepers
  }
}

/// Why a Photo's Keeper mark stays when the User taps it on the Cluster
/// screen (spec 0001, Decisions): what a toggle fails with
/// (`Cluster.decisionToggling(_:)`).
public enum KeeperMarkRefusal: Error, Sendable, Hashable {
  /// The Photo is a favorite, which its Cluster always keeps: the User
  /// unfavorites it in Photos first.
  case favorite
  /// The Photo is its Cluster's last Keeper: a Cluster keeps at least one of
  /// its Photos.
  case lastKeeper
}

/// The User's Decisions, at most one on each set of Photos, which the
/// Library Model applies to the Clusters it groups.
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

  /// These Decisions, with those given in place of any on the same Photos.
  func merging(_ newer: Decisions) -> Decisions {
    Decisions(Array(byPhotos.values) + Array(newer.byPhotos.values))
  }

  /// The Clusters given, each with the Decision that applies to it: the one
  /// on exactly its Photos, where there is one. A Cluster without one has
  /// changed since its Decision where some Decision holds any of its Photos.
  func applied(to clusters: [Cluster]) -> [Cluster] {
    clusters.map { cluster in
      let photoIDs = Set(cluster.id)
      var decided = cluster
      decided.decision = byPhotos[photoIDs]
      decided.hasChangedSinceItsDecision =
        decided.decision == nil && !decidedPhotos.isDisjoint(with: photoIDs)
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
}

/// Where the Library Model keeps what outlives the app: the Analyses, the
/// User's Decisions and the settings, as `SwiftDataStore` keeps all three in
/// one store.
public typealias LibraryModelStore = AnalysisStore & DecisionStore & SettingsStore
