import Foundation
import PhotoDupCleanerCore
import Testing

@Test func anAnalysisComesBackFromTheStoreWithEveryValue() async throws {
  let store = try SwiftDataStore()
  let withoutFace = analysis(
    of: "a", featurePrint: [0.28, 0.96], aestheticsScore: -0.5, sharpness: 0.0042)
  let withFace = analysis(of: "b", faceCaptureQuality: 0.73)

  try await store.save([withoutFace, withFace])

  #expect(try await store.analyses() == [withoutFace, withFace])
}

@Test func aNewStoreHoldsNoAnalysis() async throws {
  #expect(try await SwiftDataStore().analyses() == [])
}

@Test func twoStoresInMemoryKeepTheirAnalysesApart() async throws {
  let one = try SwiftDataStore()
  let other = try SwiftDataStore()

  try await one.save([analysis(of: "a")])

  #expect(try await other.analyses() == [])
}

@Test func theStoreKeepsOneAnalysisPerPhoto() async throws {
  let store = try SwiftDataStore()
  let newer = analysis(of: "a", sharpness: 0.002)

  try await store.save([analysis(of: "a", sharpness: 0.001)])
  try await store.save([newer])

  #expect(try await store.analyses() == [newer])
}

@Test func deletingAnalysesRemovesThoseOfThePhotosNamedAndKeepsTheRest() async throws {
  let store = try SwiftDataStore()
  try await store.save([analysis(of: "a"), analysis(of: "b"), analysis(of: "c")])

  try await store.deleteAnalyses(of: ["a", "c"])

  #expect(try await store.analyses() == [analysis(of: "b")])
}

@Test func deletingTheAnalysesOfNoPhotoKeepsEveryAnalysis() async throws {
  let store = try SwiftDataStore()
  try await store.save([analysis(of: "a"), analysis(of: "b")])

  try await store.deleteAnalyses(of: [])

  #expect(try await store.analyses() == [analysis(of: "a"), analysis(of: "b")])
}

@Test func deletingTheAnalysisOfAPhotoTheStoreHoldsNoneOfChangesNothing() async throws {
  let store = try SwiftDataStore()
  try await store.save([analysis(of: "a")])

  try await store.deleteAnalyses(of: ["unknown"])

  #expect(try await store.analyses() == [analysis(of: "a")])
}

@Test func anAnalysisDeletedOnDiskStaysDeletedForTheNextStore() async throws {
  let directory = temporaryDirectory()
  let store = try SwiftDataStore(directory: directory)
  try await store.save([analysis(of: "a"), analysis(of: "b")])

  try await store.deleteAnalyses(of: ["a"])

  #expect(try await SwiftDataStore(directory: directory).analyses() == [analysis(of: "b")])
}

@Test func analysesOnDiskOutliveTheirStore() async throws {
  let directory = temporaryDirectory()
  try await SwiftDataStore(directory: directory).save([analysis(of: "a")])

  #expect(try await SwiftDataStore(directory: directory).analyses() == [analysis(of: "a")])
}

@Test func aStoreOnDiskKeepsItsDirectoryOutOfBackups() throws {
  let directory = temporaryDirectory()

  _ = try SwiftDataStore(directory: directory)

  // A URL of its own, since a URL caches the resource values it has read.
  let values = try URL(filePath: directory.path(percentEncoded: false))
    .resourceValues(forKeys: [.isExcludedFromBackupKey])
  #expect(values.isExcludedFromBackup == true)
}

@Test func aStoreOpenedErasingStartsEmpty() async throws {
  let directory = temporaryDirectory()
  try await SwiftDataStore(directory: directory).save([analysis(of: "a")])

  #expect(try await SwiftDataStore(directory: directory, erasing: true).analyses() == [])
}

@Test func aStoreErasedOnItsFirstOpeningStartsEmpty() async throws {
  #expect(try await SwiftDataStore(directory: temporaryDirectory(), erasing: true).analyses() == [])
}

@Test func aDecisionComesBackFromTheStoreWithItsPhotosAndItsKeepers() async throws {
  let store = try SwiftDataStore()
  let decision = Decision(photoIDs: ["a", "b", "c"], keepers: ["a", "c"])

  try await store.save(decision)

  #expect(try await store.decisions() == [decision])
}

@Test func aNewStoreHoldsNoDecision() async throws {
  #expect(try await SwiftDataStore().decisions() == [])
}

@Test func theStoreKeepsOneDecisionPerSetOfPhotos() async throws {
  let store = try SwiftDataStore()
  let newer = Decision(photoIDs: ["b", "a"], keepers: ["b"])

  try await store.save(Decision(photoIDs: ["a", "b"], keepers: ["a"]))
  try await store.save(newer)

  #expect(try await store.decisions() == [newer])
}

@Test func theStoreKeepsDecisionsOnDifferentSetsOfPhotosThoughTheyShareSome() async throws {
  let store = try SwiftDataStore()
  let (two, three) = (
    Decision(photoIDs: ["a", "b"], keepers: ["b"]),
    Decision(photoIDs: ["a", "b", "c"], keepers: ["a"])
  )

  try await store.save(two)
  try await store.save(three)

  #expect(try await Set(store.decisions()) == [two, three])
}

@Test func decisionsOnDiskOutliveTheirStore() async throws {
  let directory = temporaryDirectory()
  let decision = Decision(photoIDs: ["a", "b"], keepers: ["a"])
  try await SwiftDataStore(directory: directory).save(decision)

  #expect(try await SwiftDataStore(directory: directory).decisions() == [decision])
}

@Test func aStoreOpenedErasingHoldsNoDecision() async throws {
  let directory = temporaryDirectory()
  try await SwiftDataStore(directory: directory).save(
    Decision(photoIDs: ["a", "b"], keepers: ["a"]))

  #expect(try await SwiftDataStore(directory: directory, erasing: true).decisions() == [])
}

@Test func deletingTheAnalysesOfADecisionsPhotosKeepsTheDecision() async throws {
  let store = try SwiftDataStore()
  let decision = Decision(photoIDs: ["a", "b"], keepers: ["a"])
  try await store.save([analysis(of: "a"), analysis(of: "b")])
  try await store.save(decision)

  try await store.deleteAnalyses(of: ["a", "b"])

  #expect(try await store.decisions() == [decision])
}

/// Settings that differ from the defaults in every value.
private let calibrated = Settings(
  grouping: GroupingSettings(
    duplicateThreshold: 0.15, similarThreshold: 0.65, timeWindow: 300, groupsScreenshots: true),
  ranking: RankingSettings(
    weights: RankingSettings.Weights(
      faceQuality: 0.1, sharpness: 0.2, aesthetics: 0.3, pixelCount: 0.4),
    prefersEditedPhotos: false))

@Test func theSettingsComeBackFromTheStoreWithEveryValue() async throws {
  let store = try SwiftDataStore()

  try await store.save(calibrated)

  #expect(try await store.settings() == calibrated)
}

@Test func aNewStoreHoldsNoSettings() async throws {
  #expect(try await SwiftDataStore().settings() == nil)
}

@Test func theStoreKeepsTheSettingsSavedLast() async throws {
  let store = try SwiftDataStore()

  try await store.save(Settings())
  try await store.save(calibrated)

  #expect(try await store.settings() == calibrated)
}

@Test func settingsOnDiskOutliveTheirStore() async throws {
  let directory = temporaryDirectory()
  try await SwiftDataStore(directory: directory).save(calibrated)

  #expect(try await SwiftDataStore(directory: directory).settings() == calibrated)
}

@Test func aStoreOpenedErasingHoldsNoSettings() async throws {
  let directory = temporaryDirectory()
  try await SwiftDataStore(directory: directory).save(calibrated)

  #expect(try await SwiftDataStore(directory: directory, erasing: true).settings() == nil)
}

@Test func theSettingsAreKeptBesideTheAnalysesAndTheDecisions() async throws {
  let store = try SwiftDataStore()
  let decision = Decision(photoIDs: ["a", "b"], keepers: ["a"])
  try await store.save([analysis(of: "a"), analysis(of: "b")])
  try await store.save(decision)

  try await store.save(calibrated)

  #expect(try await store.analyses() == [analysis(of: "a"), analysis(of: "b")])
  #expect(try await store.decisions() == [decision])
  #expect(try await store.settings() == calibrated)
}

@Test func aStoreOfSpec0001OpensWithItsAnalysesItsDecisionsAndItsSettings() async throws {
  let directory = temporaryDirectory()
  let (modified, made) = (
    Date(timeIntervalSince1970: 1_780_308_000), Date(timeIntervalSince1970: 1_780_400_000.5)
  )
  try StoreOfSpec0001.write(
    to: directory,
    analyses: [
      .init(
        photoID: "a", photoModificationDate: modified, version: 1, featurePrint: [0.28, 0.96],
        aestheticsScore: -0.5, isUtility: false, faceCaptureQuality: nil, sharpness: 0.0042,
        madeAt: made),
      .init(
        photoID: "b", photoModificationDate: modified, version: 1, featurePrint: [0.6, 0.8],
        aestheticsScore: 0.25, isUtility: false, faceCaptureQuality: 0.73, sharpness: 0.001,
        madeAt: made),
    ],
    decisions: [.init(photos: #"["a","b"]"#, keepers: ["b"])],
    settings: .init(
      key: "settings", duplicateThreshold: 0.15, similarThreshold: 0.65, timeWindow: 300,
      groupsScreenshots: true, faceQualityWeight: 0.1, sharpnessWeight: 0.2, aestheticsWeight: 0.3,
      pixelCountWeight: 0.4, prefersEditedPhotos: false))

  let store = try SwiftDataStore(directory: directory)

  #expect(
    try await store.analyses() == [
      analysis(of: "a", featurePrint: [0.28, 0.96], aestheticsScore: -0.5, sharpness: 0.0042),
      analysis(of: "b", faceCaptureQuality: 0.73),
    ])
  #expect(try await store.decisions() == [Decision(photoIDs: ["a", "b"], keepers: ["b"])])
  #expect(try await store.settings() == calibrated)
}
