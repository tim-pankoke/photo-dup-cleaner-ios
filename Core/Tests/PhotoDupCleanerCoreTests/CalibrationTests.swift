// The Library Model under test runs on the Stand-ins, which exist in debug
// builds only.
#if DEBUG
  import PhotoDupCleanerCore
  import Testing

  // Calibration on the Library Model (spec 0001, Settings): its settings,
  // each change of which groups and ranks its Photos again at once, without
  // a Scan; its Near Misses; and its settings kept in its store. Mostly on
  // the near-misses Fixture: a series of four shots, and a fifth taken once
  // the camera had moved, which lies from 0.55 to 0.65 from each of them.

  /// The four shots of the near-misses Fixture's series, in creation order.
  private let shots = [
    "near-misses-shot-1", "near-misses-shot-2", "near-misses-shot-3", "near-misses-shot-4",
  ]
  /// Its fifth shot, taken once the camera had moved.
  private let moved = "near-misses-shot-after-the-camera-moved"

  @MainActor @Test func byDefaultTheModelHasTheSettingsOfSpec0001() throws {
    #expect(try model(of: Fixture.nearMisses.photos).settings == Settings())
  }

  @MainActor @Test func beforeTheFirstScanTheModelHasNoNearMisses() throws {
    #expect(try model(of: Fixture.nearMisses.photos).nearMisses.isEmpty)
  }

  @MainActor @Test func aScanFindsTheShotAfterTheCameraMovedANearMissOfEachShotClosestFirst()
    async throws
  {
    let model = try model(of: Fixture.nearMisses.photos)

    await model.scan()

    #expect(model.photoGroups.map(\.id) == [shots])
    #expect(Set(model.nearMisses.map(\.earlier.id)) == Set(shots))
    #expect(model.nearMisses.allSatisfy { $0.later.id == moved })
    #expect(model.nearMisses.map(\.distance) == model.nearMisses.map(\.distance).sorted())
    #expect(
      model.nearMisses.allSatisfy { DefaultThreshold.similar <= $0.distance && $0.distance <= 0.7 })
  }

  @MainActor @Test func aScanOfPhotosWithoutAPairInTheBandFindsNoNearMiss() async throws {
    let model = try model(of: Fixture.series.photos)

    await model.scan()

    #expect(model.photoGroups.count == 2)
    #expect(model.nearMisses.isEmpty)
  }

  @MainActor @Test func aLooserSimilarThresholdAddsThePhotoToItsPhotoGroupAtOnceWithoutAScan()
    async throws
  {
    let (model, library, analyzer, _) = try await scanned(Fixture.nearMisses.photos)
    let (analyses, thumbnails) = (analyzer.calls, library.thumbnailRequests)

    model.settings.grouping.similarThreshold = 0.7
    await model.waitUntilTheSettingsApply()

    #expect(model.photoGroups.map(\.id) == [shots + [moved]])
    #expect(model.photoGroups.map(\.tier) == [.similar])
    #expect(model.nearMisses.isEmpty)
    #expect(model.scanState == .complete)
    #expect(analyzer.calls == analyses)
    #expect(library.thumbnailRequests == thumbnails)
  }

  @MainActor @Test func aTighterSimilarThresholdSplitsTheSeriesIntoNearMissesAtOnce() async throws {
    let (model, _, _, _) = try await scanned(Fixture.nearMisses.photos)

    // The shots lie from 0.1 to 0.3 apart, and the fifth farther.
    model.settings.grouping.similarThreshold = 0.1
    await model.waitUntilTheSettingsApply()

    #expect(model.photoGroups.isEmpty)
    #expect(model.nearMisses.count == 6)
    #expect(Set(model.nearMisses.flatMap(\.id)) == Set(shots))
  }

  @MainActor @Test func theSimilarThresholdMovedBackGroupsThePhotosAsBefore() async throws {
    let (model, _, _, _) = try await scanned(Fixture.nearMisses.photos)
    let (photoGroups, nearMisses) = (model.photoGroups, model.nearMisses)
    model.settings.grouping.similarThreshold = 0.7
    await model.waitUntilTheSettingsApply()

    model.settings.grouping.similarThreshold = 0.5
    await model.waitUntilTheSettingsApply()

    #expect(model.photoGroups == photoGroups)
    #expect(model.nearMisses == nearMisses)
  }

  /// As a slider moves faster than the model groups: the second value comes
  /// before the first is grouped. The grouping of the first publishes its
  /// Photo Groups all the same, so that the User sees them change while the
  /// slider moves, and the last Photo Groups are those of the second.
  @MainActor @Test func aSettingChangedWhileItsLastValueIsGroupedShowsBothValuesInTurn()
    async throws
  {
    let (model, _, _, _) = try await scanned(Fixture.nearMisses.photos)
    let shown = Recording { model.photoGroups.map(\.id) }

    model.settings.grouping.similarThreshold = 0.7
    model.settings.grouping.similarThreshold = 0.1
    await model.waitUntilTheSettingsApply()

    #expect(await shown.values(once: 3) == [[shots], [shots + [moved]], []])
  }

  @MainActor @Test func aShorterTimeWindowLeavesTheShotsTakenFartherApartOutAtOnce() async throws {
    let (model, _, _, _) = try await scanned(Fixture.nearMisses.photos)

    // The shots are taken half a minute apart: none is the neighbour of
    // another in a time window of 10 seconds.
    model.settings.grouping.timeWindow = 10
    await model.waitUntilTheSettingsApply()

    #expect(model.photoGroups.isEmpty)
    #expect(model.nearMisses.isEmpty)
  }

  @MainActor @Test func theSwitchForScreenshotsGroupsThemAtOnceAndLeavesThemOutAgain() async throws
  {
    let (model, _, _, _) = try await scanned(Fixture.screenshots.photos)
    let leftOut = model.photoGroups
    try #require(leftOut.map(\.id) == [["screenshots-2", "screenshots-copy"]])

    model.settings.grouping.groupsScreenshots = true
    await model.waitUntilTheSettingsApply()

    #expect(
      model.photoGroups.map(\.id) == [
        ["screenshots-screen-1", "screenshots-screen-2"],
        ["screenshots-2", "screenshots-screenshot-of-the-second", "screenshots-copy"],
      ])

    model.settings.grouping.groupsScreenshots = false
    await model.waitUntilTheSettingsApply()

    #expect(model.photoGroups == leftOut)
  }

  /// The newest Photo Group of the favorites-and-edited Fixture is its series
  /// of three shots, whose third is edited and scores lowest of them.
  @MainActor @Test func theSwitchForEditedPhotosRanksAgainAtOnce() async throws {
    let (model, _, _, _) = try await scanned(Fixture.favoritesAndEdited.photos)
    let edited = "favorites-and-edited-shot-3"
    try #require(model.photoGroups.first?.suggestion.keepers == [edited])

    model.settings.ranking.prefersEditedPhotos = false
    await model.waitUntilTheSettingsApply()

    let ranked = try #require(model.photoGroups.first?.suggestion.rankedPhotos)
    #expect(ranked.map(\.score) == ranked.map(\.score).sorted(by: >))
    #expect(ranked.last?.id == edited)
    #expect(model.photoGroups.first?.suggestion.keepers == [ranked[0].id])
  }

  /// The copies-far-apart Fixture's Photo Group: its second Photo, at
  /// 4032 × 3024, and its copies at 1600 × 1200 and 400 × 300.
  @MainActor @Test func aWeightRanksAgainAtOnce() async throws {
    let (model, _, _, _) = try await scanned(Fixture.copiesFarApart.photos)

    model.settings.ranking.weights = RankingSettings.Weights(
      faceQuality: 0, sharpness: 0, aesthetics: 0, pixelCount: 1)
    await model.waitUntilTheSettingsApply()

    // Each Photo's score is its pixel count's share of the largest.
    let scores = try #require(model.photoGroups.first).suggestion.rankedPhotos.map(\.score.value)
    let largest = 4032.0 * 3024
    let expected = [1, 1600 * 1200 / largest, 400 * 300 / largest]
    #expect(scores.count == 3)
    #expect(zip(scores, expected).allSatisfy { abs($0 - $1) < 1e-9 })
  }

  @MainActor @Test func theDuplicateThresholdRaisedAboveTheSimilarRaisesItAndBothApply()
    async throws
  {
    let (model, _, _, _) = try await scanned(Fixture.nearMisses.photos)
    try #require(model.photoGroups.map(\.tier) == [.similar])

    model.settings.grouping.similarThreshold = 0.3
    model.settings.grouping.duplicateThreshold = 0.45
    await model.waitUntilTheSettingsApply()

    #expect(model.settings.grouping.duplicateThreshold == 0.45)
    #expect(model.settings.grouping.similarThreshold == 0.45)
    // The shots lie closer together than the Duplicate threshold now.
    #expect(model.photoGroups.map(\.id) == [shots])
    #expect(model.photoGroups.map(\.tier) == [.duplicate])
  }

  @MainActor @Test func theSimilarThresholdLoweredBelowTheDuplicateLowersItAndBothApply()
    async throws
  {
    let (model, _, _, _) = try await scanned(Fixture.nearMisses.photos)

    model.settings.grouping.similarThreshold = 0.05
    await model.waitUntilTheSettingsApply()

    #expect(model.settings.grouping.duplicateThreshold == 0.05)
    #expect(model.settings.grouping.similarThreshold == 0.05)
    #expect(model.photoGroups.isEmpty)
  }

  @MainActor @Test
  func aDecisionWhosePhotoGroupASliderChangesIsMarkedAndReturnsWhenTheSliderMovesBack()
    async throws
  {
    let (model, _, _, store) = try await scanned(Fixture.nearMisses.photos)
    let series = try #require(model.photoGroups.first)
    let keeper = try #require(series.suggestion.rankedPhotos.last?.id)
    await model.toggleKeeper(keeper, in: series.id)
    let decision = try #require(model.photoGroups.first?.decision)

    model.settings.grouping.similarThreshold = 0.7
    await model.waitUntilTheSettingsApply()

    let changed = try #require(model.photoGroups.first)
    #expect(changed.id == shots + [moved])
    #expect(changed.hasChangedSinceItsDecision)
    #expect(changed.decision == nil)
    #expect(changed.keepers == changed.suggestion.keepers)
    #expect(try await store.decisions() == [decision])

    model.settings.grouping.similarThreshold = 0.5
    await model.waitUntilTheSettingsApply()

    let returned = try #require(model.photoGroups.first)
    #expect(returned.id == shots)
    #expect(returned.decision == decision)
    #expect(!returned.hasChangedSinceItsDecision)
    #expect(returned.keeps(keeper))
  }

  /// Settings that differ from the defaults in every setting, and that group
  /// all five shots of the near-misses Fixture into one Photo Group, with the
  /// Similar threshold loosened to 0.7.
  private let everySettingChanged = Settings(
    grouping: GroupingSettings(
      duplicateThreshold: 0.05, similarThreshold: 0.7, timeWindow: 300, groupsScreenshots: true),
    ranking: RankingSettings(
      weights: RankingSettings.Weights(
        faceQuality: 0.5, sharpness: 0.9, aesthetics: 0.1, pixelCount: 0.3),
      prefersEditedPhotos: false))

  @MainActor @Test func theSettingsSurviveANewModelOnTheSameStoreAtLaunch() async throws {
    let (model, _, _, store) = try await scanned(Fixture.nearMisses.photos)
    model.settings = everySettingChanged
    await model.waitUntilTheSettingsApply()

    let launched = try PhotoDupCleanerCoreTests.model(of: Fixture.nearMisses.photos, store: store)
    await launched.groupThePhotosFromTheStoredAnalyses()

    #expect(launched.settings == everySettingChanged)
    #expect(launched.photoGroups.map(\.id) == [shots + [moved]])
  }

  @MainActor @Test func theSettingsSurviveANewModelOnTheSameStoreAndItsScan() async throws {
    let (model, _, _, store) = try await scanned(Fixture.nearMisses.photos)
    model.settings = everySettingChanged
    await model.waitUntilTheSettingsApply()

    let launched = try PhotoDupCleanerCoreTests.model(of: Fixture.nearMisses.photos, store: store)
    await launched.scan()

    #expect(launched.settings == everySettingChanged)
    #expect(launched.photoGroups.map(\.id) == [shots + [moved]])
  }

  /// The settings that the UI test of the settings kept across launches
  /// moves on the Calibration panel, each to an end of its range away from
  /// its default, on the favorites-and-edited Fixture. Its series of three
  /// shots lie from 0.1 to 0.3 apart, as those of the near-misses Fixture:
  /// with the Duplicate threshold at its top, they are a Duplicate
  /// Photo Group. With edited Photos not preferred and sharpness counting for
  /// nothing, aesthetics alone ranks them, and the edited third shot first:
  /// neither a face nor the pixel count, equal on every shot, counts. The
  /// Fixture's second Photo and its edited copy score the same, and so, with
  /// edited Photos not preferred, rank in creation order behind the favorite
  /// copy: the edited copy, saved a week later, last.
  @MainActor @Test func theKeptSettingsGroupAndRankThePhotoGroupsAtLaunch() async throws {
    let (model, _, _, store) = try await scanned(Fixture.favoritesAndEdited.photos)
    model.settings = Settings(
      grouping: GroupingSettings(
        duplicateThreshold: 0.5, similarThreshold: 1, timeWindow: 10, groupsScreenshots: true),
      ranking: RankingSettings(
        weights: RankingSettings.Weights(
          faceQuality: 1, sharpness: 0, aesthetics: 1, pixelCount: 1),
        prefersEditedPhotos: false))
    await model.waitUntilTheSettingsApply()

    let launched = try PhotoDupCleanerCoreTests.model(
      of: Fixture.favoritesAndEdited.photos, store: store)
    await launched.groupThePhotosFromTheStoredAnalyses()

    try #require(launched.photoGroups.map(\.tier) == [.duplicate, .duplicate, .duplicate])
    let series = launched.photoGroups[0]
    #expect(
      series.id == [
        "favorites-and-edited-shot-1", "favorites-and-edited-shot-2", "favorites-and-edited-shot-3",
      ])
    let ranked = series.suggestion.rankedPhotos
    #expect(ranked.first?.id == "favorites-and-edited-shot-3")
    #expect(ranked.map(\.score) == ranked.map(\.score).sorted(by: >))
    #expect(series.keepers == ["favorites-and-edited-shot-3"])
    #expect(
      launched.photoGroups[1].suggestion.rankedPhotos.map(\.id) == [
        "favorites-and-edited-favorite", "favorites-and-edited-2", "favorites-and-edited-edited",
      ])
  }

  @MainActor @Test func aNewModelOnAStoreWithoutSettingsHasTheDefaultsAtLaunch() async throws {
    let (_, _, _, store) = try await scanned(Fixture.nearMisses.photos)

    let launched = try PhotoDupCleanerCoreTests.model(of: Fixture.nearMisses.photos, store: store)
    await launched.groupThePhotosFromTheStoredAnalyses()

    #expect(launched.settings == Settings())
    #expect(launched.photoGroups.map(\.id) == [shots])
  }

  @MainActor @Test(arguments: [LibraryAccess.notYetAsked, .denied])
  func aNewModelReadsTheSettingsAtLaunchThoughItCannotReadTheLibrary(access: LibraryAccess)
    async throws
  {
    let store = try SwiftDataStore()
    try await store.save(everySettingChanged)

    let launched = try model(of: Fixture.nearMisses.photos, access: access, store: store)
    await launched.groupThePhotosFromTheStoredAnalyses()

    #expect(launched.settings == everySettingChanged)
  }

  @MainActor @Test func aSettingChangedBeforeTheStoredSettingsAreReadTakesPrecedence() async throws
  {
    let store = try SwiftDataStore()
    try await store.save(everySettingChanged)
    let launched = try model(of: Fixture.nearMisses.photos, store: store)

    launched.settings.grouping.duplicateThreshold = 0.2
    await launched.groupThePhotosFromTheStoredAnalyses()
    await launched.waitUntilTheSettingsApply()

    #expect(launched.settings == Settings(grouping: GroupingSettings(duplicateThreshold: 0.2)))
    #expect(try await store.settings() == launched.settings)
  }

  @MainActor @Test func aSettingTheStoreCannotSaveAppliesAllTheSame() async throws {
    let model = try model(of: Fixture.nearMisses.photos, store: FailingStore())
    await model.scan()

    model.settings.grouping.similarThreshold = 0.7
    await model.waitUntilTheSettingsApply()

    #expect(model.photoGroups.map(\.id) == [shots + [moved]])
  }

  @MainActor @Test(.waitLimit) func aSettingChangedWhileAScanRunsAppliesToThePhotoGroupsItGroups()
    async throws
  {
    let (model, analyzer, scan) = try await scanCaught(after: 6, of: Fixture.nearMisses.photos)

    model.settings.grouping.similarThreshold = 0.7
    analyzer.letGo()
    await scan.value
    await model.waitUntilTheSettingsApply()

    #expect(model.scanState == .complete)
    #expect(model.photoGroups.map(\.id) == [shots + [moved]])
    #expect(model.nearMisses.isEmpty)
  }

  @MainActor @Test func aSettingChangedBeforeTheFirstScanAppliesToThePhotoGroupsItGroups()
    async throws
  {
    let model = try model(of: Fixture.nearMisses.photos)
    model.settings.grouping.similarThreshold = 0.7
    await model.waitUntilTheSettingsApply()
    #expect(model.photoGroups.isEmpty)

    await model.scan()

    #expect(model.photoGroups.map(\.id) == [shots + [moved]])
  }
#endif
