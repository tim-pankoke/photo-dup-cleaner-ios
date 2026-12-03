import Foundation
import SwiftData

/// Keeps the Analyses, the User's Decisions and the settings with SwiftData,
/// in a file of its own or in memory.
public actor SwiftDataStore: LibraryModelStore, ModelActor {
  public nonisolated let modelContainer: ModelContainer
  public nonisolated let modelExecutor: any ModelExecutor

  /// A store in memory, which holds nothing until something is saved and
  /// shares nothing with any other store.
  public init() throws {
    try self.init(ModelConfiguration(UUID().uuidString, isStoredInMemoryOnly: true))
  }

  /// The store in `directory`, which it creates where it is missing. Erasing
  /// deletes the store's files first, and nothing else in the directory.
  ///
  /// The store keeps the whole directory out of iCloud and computer backups,
  /// so that nothing derived from a Photo leaves the iPhone that way either
  /// (spec 0001, story 65); a later Scan makes the Analyses again, and the
  /// Decisions and the settings stay behind with them. So `directory` is the
  /// store's own.
  public init(directory: URL, erasing: Bool = false) throws {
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
    try self.init(ModelConfiguration(url: directory.appending(path: fileName)))
  }

  private init(_ configuration: ModelConfiguration) throws {
    // A store of a version without Decisions or settings gains them by
    // SwiftData's lightweight migration, keeping what it holds.
    let container = try ModelContainer(
      for: StoredAnalysis.self, StoredDecision.self, StoredSettings.self,
      configurations: configuration)
    modelContainer = container
    modelExecutor = DefaultSerialModelExecutor(modelContext: ModelContext(container))
  }

  public func analyses() throws -> [Analysis] {
    try modelContext.fetch(FetchDescriptor<StoredAnalysis>(sortBy: [SortDescriptor(\.photoID)]))
      .map(\.analysis)
  }

  public func save(_ analyses: [Analysis]) throws {
    for analysis in analyses {
      modelContext.insert(StoredAnalysis(analysis))
    }
    try modelContext.save()
  }

  public func deleteAnalyses(of photoIDs: Set<Photo.ID>) throws {
    guard !photoIDs.isEmpty else { return }
    // Matched here rather than in a predicate, whose list of identifiers a
    // raised version makes as long as the library.
    for stored in try modelContext.fetch(FetchDescriptor<StoredAnalysis>())
    where photoIDs.contains(stored.photoID) {
      modelContext.delete(stored)
    }
    try modelContext.save()
  }

  /// Every Decision kept, in the order of their Photos' identifiers.
  public func decisions() throws -> [Decision] {
    try modelContext.fetch(FetchDescriptor<StoredDecision>(sortBy: [SortDescriptor(\.photos)]))
      .map(\.decision)
  }

  public func save(_ decision: Decision) throws {
    modelContext.insert(try StoredDecision(decision))
    try modelContext.save()
  }

  public func settings() throws -> Settings? {
    try modelContext.fetch(FetchDescriptor<StoredSettings>()).first?.settings
  }

  public func save(_ settings: Settings) throws {
    modelContext.insert(StoredSettings(settings))
    try modelContext.save()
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
@Model final class StoredDecision {
  /// The identifiers of the Decision's Photos, sorted, as a JSON array: one
  /// text for each set of identifiers, whatever characters they hold.
  @Attribute(.unique) var photos: String
  var keepers: [String]

  init(_ decision: Decision) throws {
    photos = String(decoding: try JSONEncoder().encode(decision.photoIDs.sorted()), as: UTF8.self)
    keepers = decision.keepers.sorted()
  }

  var decision: Decision {
    // Every text in the store is one that the initializer encoded.
    let photoIDs = (try? JSONDecoder().decode([Photo.ID].self, from: Data(photos.utf8))) ?? []
    return Decision(photoIDs: Set(photoIDs), keepers: Set(keepers))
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
