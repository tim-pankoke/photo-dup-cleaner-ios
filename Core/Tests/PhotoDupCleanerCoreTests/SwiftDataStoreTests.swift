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

/// The ranking settings of `changedSettings`, which differ from the defaults in
/// every value.
private let changedRanking = RankingSettings(
  weights: RankingSettings.Weights(
    faceQuality: 0.1, sharpness: 0.2, aesthetics: 0.3, pixelCount: 0.4),
  prefersEditedPhotos: false)

/// Settings that differ from the defaults in every value.
private let changedSettings = Settings(
  grouping: GroupingSettings(similarityThreshold: 0.25, groupsScreenshots: true),
  ranking: changedRanking)

@Test func theSettingsComeBackFromTheStoreWithEveryValue() async throws {
  let store = try SwiftDataStore()

  try await store.save(changedSettings)

  #expect(try await store.settings() == changedSettings)
}

@Test func aNewStoreHoldsNoSettings() async throws {
  #expect(try await SwiftDataStore().settings() == nil)
}

@Test func theStoreKeepsTheSettingsSavedLast() async throws {
  let store = try SwiftDataStore()

  try await store.save(Settings())
  try await store.save(changedSettings)

  #expect(try await store.settings() == changedSettings)
}

@Test func settingsOnDiskOutliveTheirStore() async throws {
  let directory = temporaryDirectory()
  try await SwiftDataStore(directory: directory).save(changedSettings)

  #expect(try await SwiftDataStore(directory: directory).settings() == changedSettings)
}

@Test func aStoreOpenedErasingHoldsNoSettings() async throws {
  let directory = temporaryDirectory()
  try await SwiftDataStore(directory: directory).save(changedSettings)

  #expect(try await SwiftDataStore(directory: directory, erasing: true).settings() == nil)
}

@Test func theSettingsAreKeptBesideTheAnalysesAndTheDecisions() async throws {
  let store = try SwiftDataStore()
  let decision = Decision(photoIDs: ["a", "b"], keepers: ["a"])
  try await store.save([analysis(of: "a"), analysis(of: "b")])
  try await store.save(decision)

  try await store.save(changedSettings)

  #expect(try await store.analyses() == [analysis(of: "a"), analysis(of: "b")])
  #expect(try await store.decisions() == [decision])
  #expect(try await store.settings() == changedSettings)
}

/// A store as the app wrote it once spec 0001 was complete, with two
/// Analyses, a Decision, and settings that differ from the defaults of spec
/// 0001 in every value, with the Similar threshold given.
private func storeOfSpec0001(withTheSimilarThreshold similarThreshold: Float) throws -> URL {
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
      key: "settings", duplicateThreshold: 0.15, similarThreshold: similarThreshold,
      timeWindow: 300, groupsScreenshots: true, faceQualityWeight: 0.1, sharpnessWeight: 0.2,
      aestheticsWeight: 0.3, pixelCountWeight: 0.4, prefersEditedPhotos: false))
  return directory
}

@Test func aStoreOfSpec0001OpensWithItsAnalysesAndItsDecisions() async throws {
  let store = try SwiftDataStore(directory: try storeOfSpec0001(withTheSimilarThreshold: 0.65))

  #expect(
    try await store.analyses() == [
      analysis(of: "a", featurePrint: [0.28, 0.96], aestheticsScore: -0.5, sharpness: 0.0042),
      analysis(of: "b", faceCaptureQuality: 0.73),
    ])
  #expect(try await store.decisions() == [Decision(photoIDs: ["a", "b"], keepers: ["b"])])
}

/// Whatever the Similar threshold of spec 0001 was, under the new default or
/// over it, the similarity threshold starts at its default; the Duplicate
/// threshold and the time window are gone.
@Test(arguments: [0.65, 0.15] as [Float])
func aStoreOfSpec0001KeepsItsWeightsAndSwitchesAndStartsTheSimilarityThresholdAt0Point18(
  similarThreshold: Float
) async throws {
  let store = try SwiftDataStore(
    directory: try storeOfSpec0001(withTheSimilarThreshold: similarThreshold))

  #expect(
    try await store.settings()
      == Settings(
        grouping: GroupingSettings(similarityThreshold: 0.18, groupsScreenshots: true),
        ranking: changedRanking))
}

@Test func aStoreOfSpec0001KeepsTheSimilarityThresholdChangedSinceTheUpdate() async throws {
  let directory = try storeOfSpec0001(withTheSimilarThreshold: 0.65)
  try await SwiftDataStore(directory: directory).save(changedSettings)

  #expect(try await SwiftDataStore(directory: directory).settings() == changedSettings)
}

/// The Photo Groups the store tests save hold every Photo they were made of.
@Test func thePhotoGroupsOfEveryKindHoldEveryPhoto() {
  #expect(
    photoGroupsOfEveryKind.map(\.id) == [
      ["copy", "undated"], ["screenshot", "edited", "favorite"],
    ])
}

@Test func photoGroupsComeBackFromTheStoreWithWhatTheScreensShowOfThem() async throws {
  let store = try SwiftDataStore()

  try await store.save(photoGroupsOfEveryKind)

  #expect(try await store.photoGroups() == photoGroupsOfEveryKind)
}

@Test func aNewStoreHoldsNoPhotoGroups() async throws {
  #expect(try await SwiftDataStore().photoGroups() == [])
}

@Test func theStoreKeepsThePhotoGroupsSavedLast() async throws {
  let store = try SwiftDataStore()

  try await store.save(photoGroupsOfEveryKind)
  try await store.save(Array(photoGroupsOfEveryKind.prefix(1)))

  #expect(try await store.photoGroups() == Array(photoGroupsOfEveryKind.prefix(1)))
}

@Test func noPhotoGroupSavedLastLeavesNoneInTheStore() async throws {
  let store = try SwiftDataStore()

  try await store.save(photoGroupsOfEveryKind)
  try await store.save([PhotoGroup]())

  #expect(try await store.photoGroups() == [])
}

@Test func photoGroupsOnDiskOutliveTheirStore() async throws {
  let directory = temporaryDirectory()
  try await SwiftDataStore(directory: directory).save(photoGroupsOfEveryKind)

  #expect(try await SwiftDataStore(directory: directory).photoGroups() == photoGroupsOfEveryKind)
}

@Test func aStoreOpenedErasingHoldsNoPhotoGroups() async throws {
  let directory = temporaryDirectory()
  try await SwiftDataStore(directory: directory).save(photoGroupsOfEveryKind)

  #expect(try await SwiftDataStore(directory: directory, erasing: true).photoGroups() == [])
}

@Test func thePhotoGroupsAreKeptBesideTheAnalysesTheDecisionsAndTheSettings() async throws {
  let store = try SwiftDataStore()
  let decision = Decision(photoIDs: ["a", "b"], keepers: ["a"])
  try await store.save([analysis(of: "a"), analysis(of: "b")])
  try await store.save(decision)
  try await store.save(changedSettings)

  try await store.save(photoGroupsOfEveryKind)

  #expect(try await store.analyses() == [analysis(of: "a"), analysis(of: "b")])
  #expect(try await store.decisions() == [decision])
  #expect(try await store.settings() == changedSettings)
  #expect(try await store.photoGroups() == photoGroupsOfEveryKind)
}

/// Spec 0001 kept no Photo Groups, so the first launch after the update
/// shows none until it has grouped the stored Analyses.
@Test func aStoreOfSpec0001OpensWithoutPhotoGroups() async throws {
  let store = try SwiftDataStore(directory: try storeOfSpec0001(withTheSimilarThreshold: 0.65))

  #expect(try await store.photoGroups() == [])
}

@Test(arguments: ScanOutcome.allCases)
func theLastScansOutcomeComesBackFromTheStore(outcome: ScanOutcome) async throws {
  let store = try SwiftDataStore()

  try await store.save(outcome)

  #expect(try await store.scanOutcome() == outcome)
}

@Test func aNewStoreHoldsNoScanOutcomeAsNoScanHasRunYet() async throws {
  #expect(try await SwiftDataStore().scanOutcome() == .noneYet)
}

@Test func theStoreKeepsTheScanOutcomeSavedLast() async throws {
  let store = try SwiftDataStore()

  try await store.save(ScanOutcome.unfinished)
  try await store.save(ScanOutcome.complete)

  #expect(try await store.scanOutcome() == .complete)
}

@Test func aScanOutcomeOnDiskOutlivesItsStore() async throws {
  let directory = temporaryDirectory()
  try await SwiftDataStore(directory: directory).save(ScanOutcome.cancelledByTheUser)

  #expect(try await SwiftDataStore(directory: directory).scanOutcome() == .cancelledByTheUser)
}

@Test func aStoreOpenedErasingHoldsNoScanOutcome() async throws {
  let directory = temporaryDirectory()
  try await SwiftDataStore(directory: directory).save(ScanOutcome.complete)

  #expect(try await SwiftDataStore(directory: directory, erasing: true).scanOutcome() == .noneYet)
}

/// Photos that a Scan could not analyze, each with its modification date
/// then, one of them at a fraction of a second.
private let photosNotAnalyzed: [Photo.ID: Date] = [
  "unavailable": Date(timeIntervalSince1970: 1_780_308_000),
  "unanalyzable": Date(timeIntervalSince1970: 1_780_400_000.5),
]

@Test func thePhotosNotAnalyzedComeBackFromTheStoreWithTheirModificationDates() async throws {
  let store = try SwiftDataStore()

  try await store.save(photosNotAnalyzed: photosNotAnalyzed)

  #expect(try await store.photosNotAnalyzed() == photosNotAnalyzed)
}

@Test func aNewStoreHoldsNoPhotoNotAnalyzed() async throws {
  #expect(try await SwiftDataStore().photosNotAnalyzed() == [:])
}

@Test func theStoreKeepsThePhotosNotAnalyzedSavedLast() async throws {
  let store = try SwiftDataStore()
  let savedLast = photosNotAnalyzed.filter { $0.key == "unanalyzable" }

  try await store.save(photosNotAnalyzed: photosNotAnalyzed)
  try await store.save(photosNotAnalyzed: savedLast)

  #expect(try await store.photosNotAnalyzed() == savedLast)
}

@Test func noPhotoNotAnalyzedSavedLastLeavesNoneInTheStore() async throws {
  let store = try SwiftDataStore()

  try await store.save(photosNotAnalyzed: photosNotAnalyzed)
  try await store.save(photosNotAnalyzed: [:])

  #expect(try await store.photosNotAnalyzed() == [:])
}

@Test func photosNotAnalyzedOnDiskOutliveTheirStore() async throws {
  let directory = temporaryDirectory()
  try await SwiftDataStore(directory: directory).save(photosNotAnalyzed: photosNotAnalyzed)

  #expect(try await SwiftDataStore(directory: directory).photosNotAnalyzed() == photosNotAnalyzed)
}

@Test func aStoreOpenedErasingHoldsNoPhotoNotAnalyzed() async throws {
  let directory = temporaryDirectory()
  try await SwiftDataStore(directory: directory).save(photosNotAnalyzed: photosNotAnalyzed)

  #expect(try await SwiftDataStore(directory: directory, erasing: true).photosNotAnalyzed() == [:])
}

@Test func thePhotosNotAnalyzedAreKeptBesideTheScanOutcome() async throws {
  let store = try SwiftDataStore()
  try await store.save(ScanOutcome.complete)

  try await store.save(photosNotAnalyzed: photosNotAnalyzed)

  #expect(try await store.scanOutcome() == .complete)
  #expect(try await store.photosNotAnalyzed() == photosNotAnalyzed)
}

/// Spec 0001 kept no Photo that a Scan could not analyze.
@Test func aStoreOfSpec0001OpensWithoutPhotosNotAnalyzed() async throws {
  let store = try SwiftDataStore(directory: try storeOfSpec0001(withTheSimilarThreshold: 0.65))

  #expect(try await store.photosNotAnalyzed() == [:])
}

/// Spec 0001 kept no Scan outcome, so the first launch after the update counts
/// as before the first Scan.
@Test func aStoreOfSpec0001OpensWithoutAScanOutcome() async throws {
  let store = try SwiftDataStore(directory: try storeOfSpec0001(withTheSimilarThreshold: 0.65))

  #expect(try await store.scanOutcome() == .noneYet)
}

/// As a launch with `--store-of-spec-0001` opens it, so that a UI test sees
/// the first launch after the update.
@Test func aStoreOpenedAsOneOfSpec0001KeepsWhatThatKeptAndNothingItDidNotKeep()
  async throws
{
  let directory = temporaryDirectory()
  let decision = Decision(photoIDs: ["a", "b"], keepers: ["a"])
  do {
    let store = try SwiftDataStore(directory: directory)
    try await store.save([analysis(of: "a"), analysis(of: "b")])
    try await store.save(decision)
    try await store.save(changedSettings)
    try await store.save(photoGroupsOfEveryKind)
    try await store.save(ScanOutcome.complete)
    try await store.save(photosNotAnalyzed: photosNotAnalyzed)
  }

  let store = try SwiftDataStore(directory: directory, erasingWhatSpec0001DidNotKeep: true)

  #expect(try await store.analyses() == [analysis(of: "a"), analysis(of: "b")])
  #expect(try await store.decisions() == [decision])
  #expect(try await store.settings() == changedSettings)
  #expect(try await store.photoGroups() == [])
  #expect(try await store.scanOutcome() == .noneYet)
  #expect(try await store.photosNotAnalyzed() == [:])
}

@Test func anEmptyStoreOpenedAsOneOfSpec0001HoldsNothing() async throws {
  let store = try SwiftDataStore(
    directory: temporaryDirectory(), erasingWhatSpec0001DidNotKeep: true)

  #expect(try await store.analyses() == [])
  #expect(try await store.photoGroups() == [])
  #expect(try await store.scanOutcome() == .noneYet)
  #expect(try await store.photosNotAnalyzed() == [:])
}
