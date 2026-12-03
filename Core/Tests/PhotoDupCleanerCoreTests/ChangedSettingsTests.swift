// The Library Model under test runs on the Stand-ins, which exist in debug
// builds only.
#if DEBUG
  import PhotoDupCleanerCore
  import Testing

  // The settings on the Library Model (spec 0002, Settings), which the
  // Settings screen moves: each change groups and ranks its Photos again at
  // once, without a Scan, a reset returns every setting to its default, and
  // its settings are kept in its store, a reset too. Mostly on the series
  // Fixture: a series of four shots, at the Distances that the doc comment
  // of `Fixture.series` gives, and a Photo with its copy.

  /// The four shots of the series Fixture's series, newest first.
  private let shots = ["series-shot-4", "series-shot-3", "series-shot-2", "series-shot-1"]
  /// Those of them that a similarity threshold of 0.14 still joins.
  private let closerShots = ["series-shot-4", "series-shot-3", "series-shot-1"]
  /// Its first Photo and the copy of it, newest first: the newer of its two
  /// Photo Groups.
  private let copies = ["series-copy", "series-1"]

  @MainActor @Test func byDefaultTheModelHasTheSettingsOfSpec0002() throws {
    #expect(try model(of: Fixture.series.photos).settings == Settings())
  }

  @MainActor @Test
  func aStricterSimilarityThresholdTakesAPhotoFromItsPhotoGroupAtOnceWithoutAScan() async throws {
    let (model, library, analyzer, _) = try await scanned(Fixture.series.photos)
    try #require(model.photoGroups.map(\.id) == [copies, shots])
    let (analyses, thumbnails) = (analyzer.calls, library.thumbnailRequests)

    model.settings.grouping.similarityThreshold = 0.14
    await model.waitUntilTheSettingsApply()

    #expect(model.photoGroups.map(\.id) == [copies, closerShots])
    #expect(model.scanState == .complete)
    #expect(analyzer.calls == analyses)
    #expect(library.thumbnailRequests == thumbnails)
  }

  @MainActor @Test
  func theStrictestSimilarityThresholdTakesASeriesApartAtOnceAndKeepsTheCopiesTogether()
    async throws
  {
    let (model, _, _, _) = try await scanned(Fixture.series.photos)

    model.settings.grouping.similarityThreshold = GroupingSettings.similarityThresholds.lowerBound
    await model.waitUntilTheSettingsApply()

    #expect(model.photoGroups.map(\.id) == [copies])
  }

  @MainActor @Test func theLoosestSimilarityThresholdAddsThePhotoAgainAsBefore() async throws {
    let (model, _, _, _) = try await scanned(Fixture.series.photos)
    let photoGroups = model.photoGroups
    model.settings.grouping.similarityThreshold = 0.14
    await model.waitUntilTheSettingsApply()
    try #require(model.photoGroups != photoGroups)

    model.settings.grouping.similarityThreshold = DefaultThreshold.loosestSimilarity
    await model.waitUntilTheSettingsApply()

    #expect(model.photoGroups == photoGroups)
  }

  /// As a slider moves faster than the model groups: the second value comes
  /// before the first is grouped. The grouping of the first publishes its
  /// Photo Groups all the same, so that the User sees them change while the
  /// slider moves, and the last Photo Groups are those of the second.
  @MainActor @Test func aSettingChangedWhileItsLastValueIsGroupedShowsBothValuesInTurn()
    async throws
  {
    let (model, _, _, _) = try await scanned(Fixture.series.photos)
    let shown = Recording { model.photoGroups.map(\.id) }

    model.settings.grouping.similarityThreshold = 0.14
    model.settings.grouping.similarityThreshold = 0.1
    await model.waitUntilTheSettingsApply()

    #expect(
      await shown.values(once: 3) == [[copies, shots], [copies, closerShots], [copies]])
  }

  @MainActor @Test func theSwitchForScreenshotsGroupsThemAtOnceAndLeavesThemOutAgain() async throws
  {
    let (model, _, _, _) = try await scanned(Fixture.screenshots.photos)
    let leftOut = model.photoGroups
    try #require(leftOut.map(\.id) == [["screenshots-copy", "screenshots-2"]])

    model.settings.grouping.groupsScreenshots = true
    await model.waitUntilTheSettingsApply()

    #expect(
      model.photoGroups.map(\.id) == [
        ["screenshots-copy", "screenshots-screenshot-of-the-second", "screenshots-2"],
        ["screenshots-screen-2", "screenshots-screen-1"],
      ])

    model.settings.grouping.groupsScreenshots = false
    await model.waitUntilTheSettingsApply()

    #expect(model.photoGroups == leftOut)
  }

  /// The oldest Photo Group of the favorites-and-edited Fixture is its series
  /// of three shots, whose third is edited and scores lowest of them.
  @MainActor @Test func theSwitchForEditedPhotosRanksAgainAtOnce() async throws {
    let (model, _, _, _) = try await scanned(Fixture.favoritesAndEdited.photos)
    let edited = "favorites-and-edited-shot-3"
    try #require(model.photoGroups.last?.suggestion.keepers == [edited])

    model.settings.ranking.prefersEditedPhotos = false
    await model.waitUntilTheSettingsApply()

    let ranked = try #require(model.photoGroups.last?.suggestion.rankedPhotos)
    #expect(ranked.map(\.score) == ranked.map(\.score).sorted(by: >))
    #expect(ranked.last?.id == edited)
    #expect(model.photoGroups.last?.suggestion.keepers == [ranked[0].id])
  }

  /// The copies-far-apart Fixture's Photo Group: its second Photo, at
  /// 4032 × 3024, and its copies at 1600 × 1200 and 400 × 300.
  @MainActor @Test func aWeightRanksAgainAtOnce() async throws {
    let (model, _, _, _) = try await scanned(Fixture.copiesFarApart.photos)

    model.settings.ranking.weights = RankingSettings.Weights(
      faceQuality: 0, sharpness: 0, aesthetics: 0, pixelCount: 1)
    await model.waitUntilTheSettingsApply()

    // Each Photo's score is its pixel count's share of the largest.
    let scores = try #require(model.photoGroups.first).suggestion.rankedPhotos.map(\.score)
    let largest = 4032.0 * 3024
    let expected = [1, 1600 * 1200 / largest, 400 * 300 / largest]
    #expect(scores.count == 3)
    #expect(zip(scores, expected).allSatisfy { isClose($0, to: $1) })
  }

  @MainActor @Test
  func aDecisionWhosePhotoGroupASliderChangesIsMarkedAndReturnsWhenTheSliderMovesBack()
    async throws
  {
    let (model, _, _, store) = try await scanned(Fixture.series.photos)
    let series = try #require(model.photoGroups.last)
    let keeper = try #require(series.suggestion.rankedPhotos.last?.id)
    await model.toggleKeeper(keeper, in: series.id)
    let decision = try #require(model.photoGroups.last?.decision)

    model.settings.grouping.similarityThreshold = 0.14
    await model.waitUntilTheSettingsApply()

    let changed = try #require(model.photoGroups.last)
    #expect(changed.id == closerShots)
    #expect(changed.hasChangedSinceItsDecision)
    #expect(changed.decision == nil)
    #expect(changed.keepers == changed.suggestion.keepers)
    #expect(try await store.decisions() == [decision])

    model.settings.grouping.similarityThreshold = 0.18
    await model.waitUntilTheSettingsApply()

    let returned = try #require(model.photoGroups.last)
    #expect(returned.id == shots)
    #expect(returned.decision == decision)
    #expect(!returned.hasChangedSinceItsDecision)
    #expect(returned.keeps(keeper))
  }

  /// Settings that differ from the defaults in every setting, and that group
  /// three of the four shots of the series Fixture, with the similarity
  /// threshold made stricter, 0.14.
  private let everySettingChanged = Settings(
    grouping: GroupingSettings(similarityThreshold: 0.14, groupsScreenshots: true),
    ranking: RankingSettings(
      weights: RankingSettings.Weights(
        faceQuality: 0.5, sharpness: 0.9, aesthetics: 0.1, pixelCount: 0.3),
      prefersEditedPhotos: false))

  @MainActor @Test func theSettingsSurviveANewModelOnTheSameStoreAtLaunch() async throws {
    let (model, _, _, store) = try await scanned(Fixture.series.photos)
    model.settings = everySettingChanged
    await model.waitUntilTheSettingsApply()

    let launched = try PhotoDupCleanerCoreTests.model(of: Fixture.series.photos, store: store)
    await launched.groupThePhotosFromTheStoredAnalyses()

    #expect(launched.settings == everySettingChanged)
    #expect(launched.photoGroups.map(\.id) == [copies, closerShots])
  }

  @MainActor @Test func theSettingsSurviveANewModelOnTheSameStoreAndItsScan() async throws {
    let (model, _, _, store) = try await scanned(Fixture.series.photos)
    model.settings = everySettingChanged
    await model.waitUntilTheSettingsApply()

    let launched = try PhotoDupCleanerCoreTests.model(of: Fixture.series.photos, store: store)
    await launched.scan()

    #expect(launched.settings == everySettingChanged)
    #expect(launched.photoGroups.map(\.id) == [copies, closerShots])
  }

  /// The settings that the UI test of the settings kept across launches
  /// moves on the Settings screen and under Advanced, each to an end of its
  /// range away from its default, on the favorites-and-edited Fixture: "How
  /// similar" to its looser end, the loosest similarity threshold. The three
  /// shots of its series lie closer together than the default similarity
  /// threshold, and so than the loosest too. With edited Photos not preferred
  /// and sharpness counting for nothing, aesthetics alone ranks them, and the
  /// edited third shot first: neither a face nor the pixel count, equal on
  /// every shot, counts. The Fixture's second Photo and its edited copy score
  /// the same, and so, with edited Photos not preferred, rank in creation
  /// order behind the favorite copy: the edited copy, saved a week later,
  /// last.
  @MainActor @Test func theKeptSettingsGroupAndRankThePhotoGroupsAtLaunch() async throws {
    let (model, _, _, store) = try await scanned(Fixture.favoritesAndEdited.photos)
    model.settings = Settings(
      grouping: GroupingSettings(
        similarityThreshold: DefaultThreshold.loosestSimilarity,
        groupsScreenshots: true),
      ranking: RankingSettings(
        weights: RankingSettings.Weights(
          faceQuality: 1, sharpness: 0, aesthetics: 1, pixelCount: 1),
        prefersEditedPhotos: false))
    await model.waitUntilTheSettingsApply()

    let launched = try PhotoDupCleanerCoreTests.model(
      of: Fixture.favoritesAndEdited.photos, store: store)
    await launched.groupThePhotosFromTheStoredAnalyses()

    try #require(launched.photoGroups.count == 3)
    let series = launched.photoGroups[2]
    #expect(
      series.id == [
        "favorites-and-edited-shot-3", "favorites-and-edited-shot-2", "favorites-and-edited-shot-1",
      ])
    let ranked = series.suggestion.rankedPhotos
    #expect(ranked.first?.id == "favorites-and-edited-shot-3")
    #expect(ranked.map(\.score) == ranked.map(\.score).sorted(by: >))
    #expect(series.keepers == ["favorites-and-edited-shot-3"])
    #expect(
      launched.photoGroups[0].suggestion.rankedPhotos.map(\.id) == [
        "favorites-and-edited-favorite", "favorites-and-edited-2", "favorites-and-edited-edited",
      ])
  }

  @MainActor @Test func aResetReturnsEverySettingToItsDefaultAtOnceWithoutAScan() async throws {
    let (model, library, analyzer, _) = try await scanned(Fixture.series.photos)
    model.settings = everySettingChanged
    await model.waitUntilTheSettingsApply()
    try #require(model.photoGroups.map(\.id) == [copies, closerShots])
    let (analyses, thumbnails) = (analyzer.calls, library.thumbnailRequests)

    model.resetTheSettings()
    await model.waitUntilTheSettingsApply()

    #expect(model.settings == Settings())
    #expect(model.photoGroups.map(\.id) == [copies, shots])
    #expect(model.scanState == .complete)
    #expect(analyzer.calls == analyses)
    #expect(library.thumbnailRequests == thumbnails)
  }

  @MainActor @Test func aResetSurvivesANewModelOnTheSameStoreAtLaunch() async throws {
    let (model, _, _, store) = try await scanned(Fixture.series.photos)
    model.settings = everySettingChanged
    await model.waitUntilTheSettingsApply()
    model.resetTheSettings()
    await model.waitUntilTheSettingsApply()

    let launched = try PhotoDupCleanerCoreTests.model(of: Fixture.series.photos, store: store)
    await launched.groupThePhotosFromTheStoredAnalyses()

    #expect(launched.settings == Settings())
    #expect(launched.photoGroups.map(\.id) == [copies, shots])
  }

  /// As where the User resets the settings while the store has not yet
  /// handed out those it keeps, which then show their defaults: the reset is
  /// what the User saw and chose, and stays.
  @MainActor @Test func aResetBeforeTheStoredSettingsAreReadTakesTheirPlace() async throws {
    let store = try SwiftDataStore()
    try await store.save(everySettingChanged)
    let launched = try model(of: Fixture.series.photos, store: store)

    launched.resetTheSettings()
    await launched.groupThePhotosFromTheStoredAnalyses()
    await launched.waitUntilTheSettingsApply()

    #expect(launched.settings == Settings())
    #expect(try await store.settings() == Settings())
  }

  @MainActor @Test func aNewModelOnAStoreWithoutSettingsHasTheDefaultsAtLaunch() async throws {
    let (_, _, _, store) = try await scanned(Fixture.series.photos)

    let launched = try PhotoDupCleanerCoreTests.model(of: Fixture.series.photos, store: store)
    await launched.groupThePhotosFromTheStoredAnalyses()

    #expect(launched.settings == Settings())
    #expect(launched.photoGroups.map(\.id) == [copies, shots])
  }

  @MainActor @Test(arguments: [LibraryAccess.notYetAsked, .denied])
  func aNewModelReadsTheSettingsAtLaunchThoughItCannotReadTheLibrary(access: LibraryAccess)
    async throws
  {
    let store = try SwiftDataStore()
    try await store.save(everySettingChanged)

    let launched = try model(of: Fixture.series.photos, access: access, store: store)
    await launched.groupThePhotosFromTheStoredAnalyses()

    #expect(launched.settings == everySettingChanged)
  }

  @MainActor @Test func aSettingChangedBeforeTheStoredSettingsAreReadTakesPrecedence() async throws
  {
    let store = try SwiftDataStore()
    try await store.save(everySettingChanged)
    let launched = try model(of: Fixture.series.photos, store: store)

    launched.settings.grouping.similarityThreshold = 0.2
    await launched.groupThePhotosFromTheStoredAnalyses()
    await launched.waitUntilTheSettingsApply()

    #expect(launched.settings == Settings(grouping: GroupingSettings(similarityThreshold: 0.2)))
    #expect(try await store.settings() == launched.settings)
  }

  @MainActor @Test func aSettingTheStoreCannotSaveAppliesAllTheSame() async throws {
    let model = try model(of: Fixture.series.photos, store: FailingStore())
    await model.scan()

    model.settings.grouping.similarityThreshold = 0.14
    await model.waitUntilTheSettingsApply()

    #expect(model.photoGroups.map(\.id) == [copies, closerShots])
  }

  @MainActor @Test(.waitLimit) func aSettingChangedWhileAScanRunsAppliesToThePhotoGroupsItGroups()
    async throws
  {
    let (model, analyzer, scan) = try await scanCaught(after: 6, of: Fixture.series.photos)

    model.settings.grouping.similarityThreshold = 0.14
    analyzer.letGo()
    await scan.value
    await model.waitUntilTheSettingsApply()

    #expect(model.scanState == .complete)
    #expect(model.photoGroups.map(\.id) == [copies, closerShots])
  }

  @MainActor @Test func aSettingChangedBeforeTheFirstScanAppliesToThePhotoGroupsItGroups()
    async throws
  {
    let model = try model(of: Fixture.series.photos)
    model.settings.grouping.similarityThreshold = 0.14
    await model.waitUntilTheSettingsApply()
    #expect(model.photoGroups.isEmpty)

    await model.scan()

    #expect(model.photoGroups.map(\.id) == [copies, closerShots])
  }
#endif
