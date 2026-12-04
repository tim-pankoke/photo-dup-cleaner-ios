import Foundation
import PhotoDupCleanerCore
import SwiftData

/// The store as the app wrote it once spec 0001 was complete: the file in its
/// directory, and a copy of the models it held then. The copy does not change
/// with the app's own models, so that a test opens a store as that version of
/// the app left it.
enum StoreOfSpec0001 {
  /// Writes such a store into the directory, with the rows given.
  static func write(
    to directory: URL, analyses: [StoredAnalysis], decisions: [StoredDecision],
    settings: StoredSettings
  ) throws {
    try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    let container = try ModelContainer(
      for: StoredAnalysis.self, StoredDecision.self, StoredSettings.self,
      configurations: ModelConfiguration(url: directory.appending(path: "PhotoDupCleaner.store")))
    let context = ModelContext(container)
    for analysis in analyses { context.insert(analysis) }
    for decision in decisions { context.insert(decision) }
    context.insert(settings)
    try context.save()
  }

  @Model final class StoredSettings {
    @Attribute(.unique) var key: String
    var duplicateThreshold: Float
    var similarThreshold: Float
    var timeWindow: Double
    var groupsScreenshots: Bool
    var faceQualityWeight: Double
    var sharpnessWeight: Double
    var aestheticsWeight: Double
    var pixelCountWeight: Double
    var prefersEditedPhotos: Bool

    init(
      key: String, duplicateThreshold: Float, similarThreshold: Float, timeWindow: Double,
      groupsScreenshots: Bool, faceQualityWeight: Double, sharpnessWeight: Double,
      aestheticsWeight: Double, pixelCountWeight: Double, prefersEditedPhotos: Bool
    ) {
      self.key = key
      self.duplicateThreshold = duplicateThreshold
      self.similarThreshold = similarThreshold
      self.timeWindow = timeWindow
      self.groupsScreenshots = groupsScreenshots
      self.faceQualityWeight = faceQualityWeight
      self.sharpnessWeight = sharpnessWeight
      self.aestheticsWeight = aestheticsWeight
      self.pixelCountWeight = pixelCountWeight
      self.prefersEditedPhotos = prefersEditedPhotos
    }
  }

  @Model final class StoredDecision {
    @Attribute(.unique) var photos: String
    var keepers: [String]

    init(photos: String, keepers: [String]) {
      self.photos = photos
      self.keepers = keepers
    }

    /// A Decision on the Photos given, as spec 0001 wrote it: their
    /// identifiers sorted, as a JSON array, and its Keepers sorted.
    convenience init(photos: Set<String>, keepers: Set<String>) throws {
      self.init(
        photos: String(decoding: try JSONEncoder().encode(photos.sorted()), as: UTF8.self),
        keepers: keepers.sorted())
    }
  }

  @Model final class StoredAnalysis {
    @Attribute(.unique) var photoID: String
    var photoModificationDate: Date
    var version: Int
    var featurePrint: [Float]
    var aestheticsScore: Float
    var isUtility: Bool
    var faceCaptureQuality: Float?
    var sharpness: Float
    var madeAt: Date

    init(
      photoID: String, photoModificationDate: Date, version: Int, featurePrint: [Float],
      aestheticsScore: Float, isUtility: Bool, faceCaptureQuality: Float?, sharpness: Float,
      madeAt: Date
    ) {
      self.photoID = photoID
      self.photoModificationDate = photoModificationDate
      self.version = version
      self.featurePrint = featurePrint
      self.aestheticsScore = aestheticsScore
      self.isUtility = isUtility
      self.faceCaptureQuality = faceCaptureQuality
      self.sharpness = sharpness
      self.madeAt = madeAt
    }

    /// The Analysis given, as spec 0001 wrote it.
    convenience init(_ analysis: Analysis) {
      let findings = analysis.findings
      self.init(
        photoID: analysis.photoID, photoModificationDate: analysis.photoModificationDate,
        version: analysis.version, featurePrint: findings.featurePrint.numbers,
        aestheticsScore: findings.aestheticsScore, isUtility: findings.isUtility,
        faceCaptureQuality: findings.faceCaptureQuality, sharpness: findings.sharpness,
        madeAt: analysis.madeAt)
    }
  }
}
