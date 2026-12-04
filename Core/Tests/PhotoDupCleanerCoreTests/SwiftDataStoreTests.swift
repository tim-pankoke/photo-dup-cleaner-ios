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

@Test func aReviewedDecisionComesBackFromTheStoreReviewed() async throws {
  let store = try SwiftDataStore()
  let decision = Decision(photoIDs: ["a", "b", "c"], keepers: ["a", "b", "c"], isReviewed: true)

  try await store.save(decision)

  #expect(try await store.decisions() == [decision])
}

@Test func anUnreviewedDecisionReplacesAReviewedOneOnTheSamePhotos() async throws {
  let store = try SwiftDataStore()
  let unreviewed = Decision(photoIDs: ["a", "b"], keepers: ["a", "b"])

  try await store.save(Decision(photoIDs: ["a", "b"], keepers: ["a"], isReviewed: true))
  try await store.save(unreviewed)

  #expect(try await store.decisions() == [unreviewed])
}

@Test func aReviewedDecisionOnDiskOutlivesItsStore() async throws {
  let directory = temporaryDirectory()
  let decision = Decision(photoIDs: ["a", "b"], keepers: ["a"], isReviewed: true)
  try await SwiftDataStore(directory: directory).save(decision)

  #expect(try await SwiftDataStore(directory: directory).decisions() == [decision])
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

@Test func theStoreDeletesTheDecisionsOnExactlyThePhotosGivenAndKeepsEveryOther() async throws {
  let store = try SwiftDataStore()
  let kept = [
    Decision(photoIDs: ["a", "b"], keepers: ["a"]),
    Decision(photoIDs: ["e", "f"], keepers: ["f"], isReviewed: true),
  ]
  try await store.save(Decision(photoIDs: ["a", "b", "c"], keepers: ["a"], isReviewed: true))
  try await store.save(Decision(photoIDs: ["d", "e"], keepers: ["d"]))
  for decision in kept {
    try await store.save(decision)
  }

  try await store.deleteDecisions(on: [["c", "b", "a"], ["d", "e"], ["x", "y"]])

  #expect(try await Set(store.decisions()) == Set(kept))
}

@Test func deletingTheDecisionsOnNoPhotosKeepsEveryDecision() async throws {
  let store = try SwiftDataStore()
  let decision = Decision(photoIDs: ["a", "b"], keepers: ["a"])
  try await store.save(decision)

  try await store.deleteDecisions(on: [])

  #expect(try await store.decisions() == [decision])
}

@Test func aStoreInMemoryHoldsTheDecisionsItIsGiven() async throws {
  let decisions = [
    Decision(photoIDs: ["a", "b"], keepers: ["a"], isReviewed: true),
    Decision(photoIDs: ["c", "d"], keepers: ["c", "d"]),
  ]

  #expect(try await SwiftDataStore(holding: decisions).decisions() == decisions)
}

@Test func aStoreOpenedErasingHoldsOnlyTheDecisionsItIsGiven() async throws {
  let directory = temporaryDirectory()
  try await SwiftDataStore(directory: directory).save(
    Decision(photoIDs: ["a", "b"], keepers: ["a"]))
  let given = Decision(photoIDs: ["c", "d"], keepers: ["d"], isReviewed: true)

  let store = try SwiftDataStore(directory: directory, erasing: true, holding: [given])

  #expect(try await store.decisions() == [given])
}

@Test func aDecisionTheStoreIsGivenReplacesOneItKeptOnTheSamePhotos() async throws {
  let directory = temporaryDirectory()
  try await SwiftDataStore(directory: directory).save(
    Decision(photoIDs: ["a", "b"], keepers: ["a"]))
  let given = Decision(photoIDs: ["b", "a"], keepers: ["b"], isReviewed: true)

  let store = try SwiftDataStore(directory: directory, holding: [given])

  #expect(try await store.decisions() == [given])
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

/// Its Decisions stay, and are unreviewed (spec 0002, Suggestion and
/// Decisions): a store written before reviewing held Decisions as spec 0001
/// did.
@Test func aStoreOfSpec0001OpensWithItsAnalysesAndItsDecisionsUnreviewed() async throws {
  let store = try SwiftDataStore(directory: try storeOfSpec0001(withTheSimilarThreshold: 0.65))

  #expect(
    try await store.analyses() == [
      analysis(of: "a", featurePrint: [0.28, 0.96], aestheticsScore: -0.5, sharpness: 0.0042),
      analysis(of: "b", faceCaptureQuality: 0.73),
    ])
  #expect(
    try await store.decisions() == [
      Decision(photoIDs: ["a", "b"], keepers: ["b"], isReviewed: false)
    ])
}

@Test func aStoreOfSpec0001KeepsADecisionReviewedSinceTheUpdate() async throws {
  let directory = try storeOfSpec0001(withTheSimilarThreshold: 0.65)
  let reviewed = Decision(photoIDs: ["a", "b"], keepers: ["b"], isReviewed: true)
  try await SwiftDataStore(directory: directory).save(reviewed)

  #expect(try await SwiftDataStore(directory: directory).decisions() == [reviewed])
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

/// Two Photo Groups of Photos that differ in every value the store keeps of
/// one, as grouping finds them from made-up Distances: a favorite, an edited
/// Photo and a screenshot of one moment, each of its own pixel size and
/// score; and a Photo the library gave no creation date, with its copy,
/// saved later.
private let photoGroupsOfEveryKind: [PhotoGroup] = {
  let taken = Date(timeIntervalSince1970: 1_780_308_000)
  let photos = [
    Photo(
      id: "favorite", creationDate: taken, modificationDate: taken,
      pixelSize: PixelSize(width: 4032, height: 3024), isFavorite: true),
    Photo(
      id: "edited", creationDate: taken + 30, modificationDate: taken + 86_400.25,
      pixelSize: PixelSize(width: 1600, height: 1200), isEdited: true),
    Photo(
      id: "screenshot", creationDate: taken + 60, modificationDate: nil,
      pixelSize: PixelSize(width: 1179, height: 2556), isScreenshot: true),
    Photo(
      id: "undated", creationDate: nil, modificationDate: nil,
      pixelSize: PixelSize(width: 640, height: 480)),
    Photo(
      id: "copy", creationDate: taken + 365 * 86_400, modificationDate: nil,
      pixelSize: PixelSize(width: 400, height: 300)),
  ]
  let analyses = zip(photos, [0.004, 0.001, 0.002, 0.003, 0.005] as [Float]).map {
    analysis(of: $0.id, sharpness: $1)
  }
  return Grouping.photoGroups(
    of: photos, findings: findings(of: analyses),
    distances: KeptDistances(pairs: [
      PhotoPair("favorite", "edited", distance: 0.12),
      PhotoPair("favorite", "screenshot", distance: 0.14),
      PhotoPair("edited", "screenshot", distance: 0.16),
      PhotoPair("undated", "copy", distance: 0.05),
    ]),
    settings: Settings(grouping: GroupingSettings(groupsScreenshots: true)))
}()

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

@Test(arguments: [ScanOutcome.noneYet, .complete, .cancelledByTheUser, .unfinished])
func theLastScansOutcomeComesBackFromTheStore(outcome: ScanOutcome) async throws {
  let store = try SwiftDataStore()

  try await store.save(outcome)

  #expect(try await store.scanOutcome() == outcome)
}

@Test func aNewStoreHoldsNoOutcomeAsNoScanHasRunYet() async throws {
  #expect(try await SwiftDataStore().scanOutcome() == .noneYet)
}

@Test func theStoreKeepsTheOutcomeSavedLast() async throws {
  let store = try SwiftDataStore()

  try await store.save(ScanOutcome.unfinished)
  try await store.save(ScanOutcome.complete)

  #expect(try await store.scanOutcome() == .complete)
}

@Test func anOutcomeOnDiskOutlivesItsStore() async throws {
  let directory = temporaryDirectory()
  try await SwiftDataStore(directory: directory).save(ScanOutcome.cancelledByTheUser)

  #expect(try await SwiftDataStore(directory: directory).scanOutcome() == .cancelledByTheUser)
}

@Test func aStoreOpenedErasingHoldsNoOutcome() async throws {
  let directory = temporaryDirectory()
  try await SwiftDataStore(directory: directory).save(ScanOutcome.complete)

  #expect(try await SwiftDataStore(directory: directory, erasing: true).scanOutcome() == .noneYet)
}

/// Spec 0001 kept no outcome, so the first launch after the update counts
/// as before the first Scan.
@Test func aStoreOfSpec0001OpensWithoutAnOutcome() async throws {
  let store = try SwiftDataStore(directory: try storeOfSpec0001(withTheSimilarThreshold: 0.65))

  #expect(try await store.scanOutcome() == .noneYet)
}

/// As a launch with `--store-of-spec-0001` opens it, so that a UI test sees
/// the first launch after the update.
@Test func aStoreOpenedAsOneOfSpec0001KeepsWhatThatKeptAndHoldsNoPhotoGroupsAndNoOutcome()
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
  }

  let store = try SwiftDataStore(directory: directory, erasingWhatSpec0001DidNotKeep: true)

  #expect(try await store.analyses() == [analysis(of: "a"), analysis(of: "b")])
  #expect(try await store.decisions() == [decision])
  #expect(try await store.settings() == changedSettings)
  #expect(try await store.photoGroups() == [])
  #expect(try await store.scanOutcome() == .noneYet)
}

@Test func anEmptyStoreOpenedAsOneOfSpec0001HoldsNothing() async throws {
  let store = try SwiftDataStore(
    directory: temporaryDirectory(), erasingWhatSpec0001DidNotKeep: true)

  #expect(try await store.analyses() == [])
  #expect(try await store.photoGroups() == [])
  #expect(try await store.scanOutcome() == .noneYet)
}
