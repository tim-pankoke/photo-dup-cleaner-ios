import Foundation
import SwiftData

/// Keeps the Analyses, the User's Decisions, the settings, the order, the
/// Photo Groups, the last Scan's outcome and the Photos not analyzed with
/// SwiftData, in a file of its own or in memory.
///
/// It does its work on a queue of its own, off the main thread whoever calls
/// it, so that the screen stays free while it reads and saves on a library of
/// thousands of Photos: the Library Model calls it from the main actor (spec
/// 0004, The store away from the main thread). SwiftData's default model
/// executor, which a model actor has, would do the work on the thread of the
/// call. The queue does one call at a time, in the order the calls are made,
/// and each call does all its work at once, without a pause, so that a fetch
/// after a save finds what was saved.
public actor SwiftDataStore: LibraryModelStore {
  private let modelContainer: ModelContainer
  /// The context through which the store does all its work, on its queue
  /// alone (`work(_:)`).
  private let context: ModelContext
  private let queue = DispatchSerialQueue(label: "de.tim-pankoke.PhotoDupCleaner.SwiftDataStore")

  /// The store's queue, on which it does each call.
  public nonisolated var unownedExecutor: UnownedSerialExecutor {
    queue.asUnownedSerialExecutor()
  }

  /// A store in memory, which holds nothing until something is saved and
  /// shares nothing with any other store.
  public init() throws {
    try self.init(ModelConfiguration(UUID().uuidString, isStoredInMemoryOnly: true))
  }

  /// The store in `directory`, which it creates where it is missing. Erasing
  /// deletes the store's files first, and nothing else in the directory.
  /// Erasing what spec 0001 did not keep deletes the order, the Photo
  /// Groups, the last Scan's outcome and the Photos not analyzed, and keeps
  /// the rest, so that the app launches as it does the first time after the
  /// update (`Launch`, `--store-of-spec-0001`).
  ///
  /// The store keeps the whole directory out of iCloud and computer backups,
  /// so that nothing derived from a Photo leaves the iPhone that way either
  /// (spec 0001, story 65); a later Scan makes the Analyses again, and the
  /// Decisions, the settings and the order stay behind with them. So
  /// `directory` is the store's own.
  public init(
    directory: URL, erasing: Bool = false, erasingWhatSpec0001DidNotKeep: Bool = false
  ) throws {
    let fileName = "PhotoDupCleaner.store"
    if erasing {
      // SQLite's journal files beside the store hold changes not yet written
      // into it.
      for name in [fileName, fileName + "-shm", fileName + "-wal"] {
        let path = directory.appending(path: name).path(percentEncoded: false)
        if FileManager.default.fileExists(atPath: path) {
          try FileManager.default.removeItem(atPath: path)
        }
      }
    }
    try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    var outOfBackups = URLResourceValues()
    outOfBackups.isExcludedFromBackup = true
    var excluded = directory
    try excluded.setResourceValues(outOfBackups)
    try self.init(
      ModelConfiguration(url: directory.appending(path: fileName)),
      erasingWhatSpec0001DidNotKeep: erasingWhatSpec0001DidNotKeep)
  }

  private init(
    _ configuration: ModelConfiguration, erasingWhatSpec0001DidNotKeep: Bool = false
  ) throws {
    // A store of a version without Decisions, settings, an order, Photo
    // Groups, a Scan outcome or Photos not analyzed gains them by SwiftData's
    // lightweight migration, keeping what it holds.
    let container = try ModelContainer(
      for: StoredAnalysis.self, StoredDecision.self, StoredSettings.self,
      StoredPhotoGroupOrder.self, StoredPhotoGroups.self, StoredScanOutcome.self,
      StoredPhotosNotAnalyzed.self, configurations: configuration)
    let context = ModelContext(container)
    if erasingWhatSpec0001DidNotKeep {
      try context.delete(model: StoredPhotoGroupOrder.self)
      try context.delete(model: StoredPhotoGroups.self)
      try context.delete(model: StoredScanOutcome.self)
      try context.delete(model: StoredPhotosNotAnalyzed.self)
      try context.save()
    }
    modelContainer = container
    self.context = context
  }

  // Only the Stand-ins and the tests start a store with Decisions, so only
  // debug builds can (ADR 0003).
  #if DEBUG
    /// A store in memory, as `init()` makes one, which then holds the
    /// Decisions given, as a test of the Library Model starts from them.
    public init(holding decisions: [Decision]) throws {
      try self.init()
      try Self.insert(decisions, into: modelContainer)
    }

    /// The store in `directory`, as
    /// `init(directory:erasing:erasingWhatSpec0001DidNotKeep:)` opens it,
    /// which then holds the Decisions given, each in place of any it kept on
    /// the same Photos, as the app's store holds a Fixture's on the Stand-ins
    /// with `--empty-store` (`Fixture.decisions`, `Launch`).
    public init(
      directory: URL, erasing: Bool = false, erasingWhatSpec0001DidNotKeep: Bool = false,
      holding decisions: [Decision]
    ) throws {
      try self.init(
        directory: directory, erasing: erasing,
        erasingWhatSpec0001DidNotKeep: erasingWhatSpec0001DidNotKeep)
      try Self.insert(decisions, into: modelContainer)
    }

    /// Keeps the Decisions in the container's store, each in place of any it
    /// kept on the same Photos, before the store reads anything of it.
    private static func insert(_ decisions: [Decision], into container: ModelContainer) throws {
      guard !decisions.isEmpty else { return }
      let context = ModelContext(container)
      for decision in decisions {
        context.insert(try StoredDecision(decision))
      }
      try context.save()
    }
  #endif

  public func analyses() throws -> [Analysis] {
    try work { context in
      try context.fetch(FetchDescriptor<StoredAnalysis>(sortBy: [SortDescriptor(\.photoID)]))
        .map(\.analysis)
    }
  }

  public func save(_ analyses: [Analysis]) throws {
    try work { context in
      for analysis in analyses {
        context.insert(StoredAnalysis(analysis))
      }
      try context.save()
    }
  }

  public func deleteAnalyses(of photoIDs: Set<Photo.ID>) throws {
    guard !photoIDs.isEmpty else { return }
    try work { context in
      // Matched here rather than in a predicate, whose list of identifiers a
      // raised version makes as long as the library.
      for stored in try context.fetch(FetchDescriptor<StoredAnalysis>())
      where photoIDs.contains(stored.photoID) {
        context.delete(stored)
      }
      try context.save()
    }
  }

  /// Every Decision kept, in the order of their Photos' identifiers.
  public func decisions() throws -> [Decision] {
    try work { context in
      try context.fetch(FetchDescriptor<StoredDecision>(sortBy: [SortDescriptor(\.photos)]))
        .map(\.decision)
    }
  }

  public func save(_ decision: Decision) throws {
    try work { context in
      context.insert(try StoredDecision(decision))
      try context.save()
    }
  }

  public func deleteDecisions(on photoIDs: [Set<Photo.ID>]) throws {
    let keys = Set(try photoIDs.map(StoredDecision.key(of:)))
    guard !keys.isEmpty else { return }
    try work { context in
      for stored in try context.fetch(FetchDescriptor<StoredDecision>())
      where keys.contains(stored.photos) {
        context.delete(stored)
      }
      try context.save()
    }
  }

  public func settings() throws -> Settings? {
    try work { context in
      try context.fetch(FetchDescriptor<StoredSettings>()).first?.settings
    }
  }

  public func save(_ settings: Settings) throws {
    try work { context in
      context.insert(StoredSettings(settings))
      try context.save()
    }
  }

  public func photoGroupOrder() throws -> PhotoGroupOrder {
    try work { context in
      try context.fetch(FetchDescriptor<StoredPhotoGroupOrder>()).first?.photoGroupOrder ?? .newest
    }
  }

  public func save(_ order: PhotoGroupOrder) throws {
    try work { context in
      context.insert(StoredPhotoGroupOrder(order))
      try context.save()
    }
  }

  public func photoGroups() throws -> [PhotoGroup] {
    try work { context in
      try context.fetch(FetchDescriptor<StoredPhotoGroups>()).first?.photoGroups() ?? []
    }
  }

  public func save(_ photoGroups: [PhotoGroup]) throws {
    try work { context in
      context.insert(try StoredPhotoGroups(photoGroups))
      try context.save()
    }
  }

  public func scanOutcome() throws -> ScanOutcome {
    try work { context in
      try context.fetch(FetchDescriptor<StoredScanOutcome>()).first?.scanOutcome ?? .noneYet
    }
  }

  public func save(_ outcome: ScanOutcome) throws {
    try work { context in
      context.insert(StoredScanOutcome(outcome))
      try context.save()
    }
  }

  public func photosNotAnalyzed() throws -> [Photo.ID: Date] {
    try work { context in
      try context.fetch(FetchDescriptor<StoredPhotosNotAnalyzed>()).first?.photos() ?? [:]
    }
  }

  public func save(photosNotAnalyzed: [Photo.ID: Date]) throws {
    try work { context in
      context.insert(try StoredPhotosNotAnalyzed(photosNotAnalyzed))
      try context.save()
    }
  }

  #if DEBUG
    /// How many calls the store has done its work for, and how many of those
    /// on the main thread. Only debug builds count them, for the test that
    /// the store works off the main thread when the main actor calls it
    /// (spec 0004).
    public private(set) var callsDone = 0
    public private(set) var callsDoneOnTheMainThread = 0
  #endif

  /// Does the work of one call with the store's context, as each of its
  /// methods does, on its queue, and counts where it ran in debug builds.
  private func work<Result>(_ body: (ModelContext) throws -> Result) rethrows -> Result {
    #if DEBUG
      callsDone += 1
      if Thread.isMainThread { callsDoneOnTheMainThread += 1 }
    #endif
    return try body(context)
  }
}

/// The Photos not analyzed as SwiftData keeps them: one row, whose unique key
/// makes those saved later replace the earlier, and which holds them all in
/// one value, since they are saved and read all at once.
@Model final class StoredPhotosNotAnalyzed {
  @Attribute(.unique) var key: String
  /// The Photos' identifiers with their modification dates, as JSON.
  var encoded: Data

  init(_ photos: [Photo.ID: Date]) throws {
    key = "photosNotAnalyzed"
    encoded = try JSONEncoder().encode(photos)
  }

  func photos() throws -> [Photo.ID: Date] {
    try JSONDecoder().decode([Photo.ID: Date].self, from: encoded)
  }
}

/// The order as SwiftData keeps it, beside the settings and not in them: one
/// row, whose unique key makes a newer order replace the older. A store of a
/// version before spec 0005 gains it by SwiftData's lightweight migration,
/// without a row, and so gives Newest.
@Model final class StoredPhotoGroupOrder {
  @Attribute(.unique) var key: String
  /// The order's raw value.
  var order: String

  init(_ order: PhotoGroupOrder) {
    key = "photoGroupOrder"
    self.order = order.rawValue
  }

  /// The order; Newest for a raw value of no order, which the store never
  /// writes.
  var photoGroupOrder: PhotoGroupOrder {
    PhotoGroupOrder(rawValue: order) ?? .newest
  }
}

/// The last Scan's outcome as SwiftData keeps it: one row, whose unique key
/// makes a newer Scan outcome replace the older.
@Model final class StoredScanOutcome {
  @Attribute(.unique) var key: String
  /// The Scan outcome's raw value.
  var outcome: String

  init(_ outcome: ScanOutcome) {
    key = "scanOutcome"
    self.outcome = outcome.rawValue
  }

  /// The Scan outcome; none yet for a raw value of no Scan outcome, which
  /// the store never writes.
  var scanOutcome: ScanOutcome {
    ScanOutcome(rawValue: outcome) ?? .noneYet
  }
}

/// The Photo Groups as SwiftData keeps them: one row, whose unique key makes
/// those saved later replace the earlier, and which holds them all in one
/// value, in their order, since they are saved and read all at once.
@Model final class StoredPhotoGroups {
  @Attribute(.unique) var key: String
  /// The Photo Groups as JSON (`Encoded`).
  var encoded: Data

  init(_ photoGroups: [PhotoGroup]) throws {
    key = "photoGroups"
    encoded = try JSONEncoder().encode(photoGroups.map(Encoded.init))
  }

  func photoGroups() throws -> [PhotoGroup] {
    try JSONDecoder().decode([Encoded].self, from: encoded).map(\.photoGroup)
  }

  /// A Photo Group as the store encodes it: its Suggestion's Photos in rank
  /// order, each with its score, and the Suggestion's Keepers; the Keepers
  /// of the User's Decision that applies to it, where one does, on exactly
  /// its Photos, whether the User reviewed it with that Decision, and when
  /// its Photos were last modified as reviewed; and whether it changed since
  /// a Decision. Its Photos newest first are those, sorted, and the Keepers
  /// it shows come from these.
  ///
  /// A version before reviewing encoded no review: its Photo Groups come
  /// back with their Decisions unreviewed, as the Decisions it stored do
  /// (`StoredDecision`), rather than fail to decode, which would leave the
  /// first launch after the update without the Photo Groups it showed. A
  /// version before Deleting encoded no dates as reviewed: they come back
  /// without, as the Decisions it stored do.
  private struct Encoded: Codable {
    let rankedPhotos: [RankedPhoto]
    let keepers: [Photo.ID]
    let decisionKeepers: [Photo.ID]?
    /// Nil where no Decision applies, and where a version before reviewing
    /// encoded the Photo Group; read only beside `decisionKeepers`, so that
    /// no Photo Group comes back reviewed without a Decision.
    let decisionIsReviewed: Bool?
    /// Nil where no Decision applies, and where a version before Deleting
    /// encoded the Photo Group; read only beside `decisionKeepers`.
    let decisionModificationDatesAsReviewed: [Photo.ID: Date]?
    let hasChangedSinceItsDecision: Bool

    init(_ photoGroup: PhotoGroup) {
      rankedPhotos = photoGroup.suggestion.rankedPhotos.map(RankedPhoto.init)
      keepers = photoGroup.suggestion.keepers.sorted()
      decisionKeepers = photoGroup.decision?.keepers.sorted()
      decisionIsReviewed = photoGroup.decision?.isReviewed
      decisionModificationDatesAsReviewed = photoGroup.decision?.modificationDatesAsReviewed
      hasChangedSinceItsDecision = photoGroup.hasChangedSinceItsDecision
    }

    var photoGroup: PhotoGroup {
      let ranked = rankedPhotos.map(\.rankedPhoto)
      return PhotoGroup(
        suggestion: Suggestion(rankedPhotos: ranked, keepers: Set(keepers)),
        decision: decisionKeepers.map {
          Decision(
            photoIDs: Set(ranked.map(\.id)), keepers: Set($0),
            isReviewed: decisionIsReviewed ?? false,
            modificationDatesAsReviewed: decisionModificationDatesAsReviewed ?? [:])
        },
        hasChangedSinceItsDecision: hasChangedSinceItsDecision)
    }

    struct RankedPhoto: Codable {
      let id: Photo.ID
      let creationDate: Date
      let modificationDate: Date
      let width: Int
      let height: Int
      let isFavorite: Bool
      let isEdited: Bool
      let isScreenshot: Bool
      let score: Double

      init(_ ranked: Suggestion.RankedPhoto) {
        let photo = ranked.photo
        id = photo.id
        creationDate = photo.creationDate
        modificationDate = photo.modificationDate
        width = photo.pixelSize.width
        height = photo.pixelSize.height
        isFavorite = photo.isFavorite
        isEdited = photo.isEdited
        isScreenshot = photo.isScreenshot
        score = ranked.score.value
      }

      var rankedPhoto: Suggestion.RankedPhoto {
        Suggestion.RankedPhoto(
          photo: Photo(
            id: id, creationDate: creationDate, modificationDate: modificationDate,
            pixelSize: PixelSize(width: width, height: height), isFavorite: isFavorite,
            isEdited: isEdited, isScreenshot: isScreenshot),
          score: Score(score))
      }
    }
  }
}

/// The settings as SwiftData keeps them: one row, whose unique key makes
/// newer settings replace the older.
///
/// A store of spec 0001 held a Duplicate threshold, a Similar threshold and
/// a time window, which SwiftData's lightweight migration drops, and keeps
/// its weights and switches (spec 0002, Settings). The similarity threshold
/// is a property of its own, which the migration adds at its default of
/// 0.18, so that it starts there whatever the Similar threshold was.
@Model final class StoredSettings {
  @Attribute(.unique) var key: String
  var similarityThreshold: Float = GroupingSettings().similarityThreshold.value
  var groupsScreenshots: Bool
  var faceQualityWeight: Double
  var sharpnessWeight: Double
  var aestheticsWeight: Double
  var pixelCountWeight: Double
  var prefersEditedPhotos: Bool

  init(_ settings: Settings) {
    key = "settings"
    similarityThreshold = settings.grouping.similarityThreshold.value
    groupsScreenshots = settings.grouping.groupsScreenshots
    let weights = settings.ranking.weights
    faceQualityWeight = weights.faceQuality
    sharpnessWeight = weights.sharpness
    aestheticsWeight = weights.aesthetics
    pixelCountWeight = weights.pixelCount
    prefersEditedPhotos = settings.ranking.prefersEditedPhotos
  }

  var settings: Settings {
    Settings(
      grouping: GroupingSettings(
        similarityThreshold: Distance(similarityThreshold), groupsScreenshots: groupsScreenshots),
      ranking: RankingSettings(
        weights: RankingSettings.Weights(
          faceQuality: faceQualityWeight, sharpness: sharpnessWeight,
          aesthetics: aestheticsWeight, pixelCount: pixelCountWeight),
        prefersEditedPhotos: prefersEditedPhotos))
  }
}

/// A Decision as SwiftData keeps it. The identifiers of its Photos are
/// unique, so that a newer Decision on the same Photos replaces the older
/// one.
///
/// A store of spec 0001, or of a version before reviewing, held its
/// Decisions without whether they are reviewed: SwiftData's lightweight
/// migration adds the property at its default, so that they stay, and are
/// unreviewed (spec 0002, Suggestion and Decisions). A store of a version
/// before Deleting held its reviewed Decisions without when their Photos were
/// last modified as reviewed: they come back without, and a Deletion sends
/// their Photo Groups back for review.
@Model final class StoredDecision {
  /// The identifiers of the Decision's Photos, sorted, as a JSON array: one
  /// text for each set of identifiers, whatever characters they hold.
  @Attribute(.unique) var photos: String
  var keepers: [String]
  var isReviewed = false
  /// When each of the Decision's Photos was last modified as the User
  /// reviewed them, by their identifiers, as JSON; nil where it holds none.
  var modificationDatesAsReviewed: Data?

  init(_ decision: Decision) throws {
    photos = try Self.key(of: decision.photoIDs)
    keepers = decision.keepers.sorted()
    isReviewed = decision.isReviewed
    let dates = decision.modificationDatesAsReviewed
    modificationDatesAsReviewed = dates.isEmpty ? nil : try JSONEncoder().encode(dates)
  }

  /// The unique key of a Decision on the Photos identified: their
  /// identifiers, sorted, as a JSON array.
  static func key(of photoIDs: Set<Photo.ID>) throws -> String {
    String(decoding: try JSONEncoder().encode(photoIDs.sorted()), as: UTF8.self)
  }

  var decision: Decision {
    // Every text and JSON in the store is one that the initializer encoded.
    let photoIDs = (try? JSONDecoder().decode([Photo.ID].self, from: Data(photos.utf8))) ?? []
    let dates = modificationDatesAsReviewed.flatMap {
      try? JSONDecoder().decode([Photo.ID: Date].self, from: $0)
    }
    return Decision(
      photoIDs: Set(photoIDs), keepers: Set(keepers), isReviewed: isReviewed,
      modificationDatesAsReviewed: dates ?? [:])
  }
}

/// An Analysis as SwiftData keeps it. The unique identifier makes a newer
/// Analysis of a Photo replace the older one.
@Model final class StoredAnalysis {
  @Attribute(.unique) var photoID: String
  var photoModificationDate: Date
  var version: Int
  /// The feature print as its numbers.
  var featurePrint: [Float]
  var aestheticsScore: Float
  var isUtility: Bool
  var faceCaptureQuality: Float?
  var sharpness: Float
  var madeAt: Date

  init(_ analysis: Analysis) {
    photoID = analysis.photoID
    photoModificationDate = analysis.photoModificationDate
    version = analysis.version
    featurePrint = analysis.findings.featurePrint.numbers
    aestheticsScore = analysis.findings.aestheticsScore
    isUtility = analysis.findings.isUtility
    faceCaptureQuality = analysis.findings.faceCaptureQuality
    sharpness = analysis.findings.sharpness
    madeAt = analysis.madeAt
  }

  var analysis: Analysis {
    Analysis(
      photoID: photoID, photoModificationDate: photoModificationDate, version: version,
      findings: Analysis.Findings(
        featurePrint: FeaturePrint(featurePrint), aestheticsScore: aestheticsScore,
        isUtility: isUtility,
        faceCaptureQuality: faceCaptureQuality, sharpness: sharpness),
      madeAt: madeAt)
  }
}
