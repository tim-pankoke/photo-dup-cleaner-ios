import Foundation
import SwiftData

/// Keeps the Analyses with SwiftData, in a file of its own or in memory.
public actor SwiftDataStore: AnalysisStore, ModelActor {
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
  /// (spec 0001, story 65); a later Scan makes the Analyses again. So
  /// `directory` is the store's own.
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
    let container = try ModelContainer(for: StoredAnalysis.self, configurations: configuration)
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
