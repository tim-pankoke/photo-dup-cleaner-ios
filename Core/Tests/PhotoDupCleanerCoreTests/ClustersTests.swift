// The Library Model under test runs on the Stand-ins, which exist in debug
// builds only.
#if DEBUG
  import Foundation
  import PhotoDupCleanerCore
  import Testing

  /// The Cluster of the copies-far-apart Fixture: its second Photo, and the
  /// copies saved again three months and a year later.
  private let copiesFarApart = [
    "copies-far-apart-2", "copies-far-apart-copy-1", "copies-far-apart-copy-2",
  ]

  @MainActor @Test func beforeTheFirstScanTheModelHasNoClusters() throws {
    #expect(try model(of: Fixture.copiesFarApart.photos).clusters.isEmpty)
  }

  @MainActor @Test func beforeTheFirstScanTheScreenShowsItsEmptyState() throws {
    #expect(try model(of: Fixture.copiesFarApart.photos).showsEmptyState)
  }

  @MainActor @Test(.waitLimit) func aRunningScanTakesThePlaceOfTheEmptyState() async throws {
    let (model, analyzer, scan) = try await scanCaught(after: 2, of: Fixture.small.photos)

    #expect(model.scanState == .running)
    #expect(!model.showsEmptyState)
    analyzer.letGo()
    await scan.value
  }

  @MainActor @Test func aCompleteScanThatFindsNoClusterTakesThePlaceOfTheEmptyState() async throws {
    let model = try model(of: Fixture.small.photos)

    await model.scan()

    #expect(model.clusters.isEmpty)
    #expect(!model.showsEmptyState)
  }

  @MainActor @Test func aScanGroupsCopiesOfAPhotoSavedFarApartInTimeIntoADuplicateCluster()
    async throws
  {
    let model = try model(of: Fixture.copiesFarApart.photos)

    await model.scan()

    #expect(model.clusters.map(\.id) == [copiesFarApart])
    #expect(model.clusters.map(\.tier) == [.duplicate])
  }

  @MainActor @Test
  func theClusterOfTheCopiesFarApartHasThreePairsTheirTimeGapsTheMonthsBetweenTheCopies()
    async throws
  {
    let model = try model(of: Fixture.copiesFarApart.photos)

    await model.scan()

    let pairs = try #require(model.clusters.first).pairsWithTimeGaps
    #expect(
      pairs.map { [$0.earlier.id, $0.later.id] } == [
        [copiesFarApart[0], copiesFarApart[1]], [copiesFarApart[0], copiesFarApart[2]],
        [copiesFarApart[1], copiesFarApart[2]],
      ])
    // Saved again three months and a year after the Photo they copy.
    let day: TimeInterval = 86_400
    #expect(pairs.map(\.timeGap) == [90 * day, 365 * day, 275 * day])
    #expect(pairs.allSatisfy { $0.distance < DefaultThreshold.duplicate })
  }

  /// The Clusters of the series Fixture, newest first: its series of four
  /// shots, and its first Photo with its copy saved a month later.
  private let seriesClusters = [
    ["series-shot-1", "series-shot-2", "series-shot-3", "series-shot-4"],
    ["series-1", "series-copy"],
  ]

  @MainActor @Test
  func aScanGroupsASeriesOfShotsIntoASimilarClusterBesideTheDuplicatesNewestFirst() async throws {
    let model = try model(of: Fixture.series.photos)

    await model.scan()

    #expect(model.clusters.map(\.id) == seriesClusters)
    #expect(model.clusters.map(\.tier) == [.similar, .duplicate])
  }

  @MainActor @Test func theLargestDistanceOfTheSeriesLiesBetweenTheThresholds() async throws {
    let model = try model(of: Fixture.series.photos)

    await model.scan()

    let largest = try #require(model.clusters.first?.largestDistance)
    #expect(DefaultThreshold.duplicate < largest && largest < DefaultThreshold.similar)
  }

  @MainActor @Test func aScanLeavesTheScreenshotsOutOfEveryCluster() async throws {
    let model = try model(of: Fixture.screenshots.photos)

    await model.scan()

    #expect(model.clusters.map(\.id) == [["screenshots-2", "screenshots-copy"]])
    #expect(model.photosAnalyzed == 8)
  }

  @MainActor @Test func byDefaultTheScreenListsTheClustersOfEveryTier() async throws {
    let model = try model(of: Fixture.series.photos)

    await model.scan()

    #expect(model.tierFilter == .all)
    #expect(model.clustersListed.map(\.id) == seriesClusters)
  }

  @Test func theFilterByTierOffersEveryTierFirstAndThenEachTierAloneClosestFirst() {
    #expect(TierFilter.allCases == [.all, .only(.duplicate), .only(.similar)])
  }

  @MainActor @Test(arguments: Cluster.Tier.allCases)
  func theFilterByTierListsTheClustersOfThatTierAlone(tier: Cluster.Tier) async throws {
    let model = try model(of: Fixture.series.photos)
    await model.scan()

    model.tierFilter = .only(tier)

    #expect(model.clustersListed.map(\.tier) == [tier])
    #expect(model.clusters.count == 2)
  }

  @MainActor @Test func theFilterByTierListsNoClusterWhereNoneIsOfThatTier() async throws {
    let model = try model(of: Fixture.copiesFarApart.photos)
    await model.scan()

    model.tierFilter = .only(.similar)

    #expect(model.clustersListed.isEmpty)
    #expect(model.clusters.count == 1)
  }

  @MainActor @Test func theFilterByTierBackToAllListsEveryClusterAgain() async throws {
    let model = try model(of: Fixture.series.photos)
    await model.scan()
    model.tierFilter = .only(.duplicate)

    model.tierFilter = .all

    #expect(model.clustersListed.map(\.id) == seriesClusters)
  }

  /// A Scan of the series Fixture, stopped as given once it has analyzed
  /// the first Photos given, in creation order: the model, once the Scan has
  /// stopped.
  @MainActor
  private func seriesScanStopped(as state: LibraryModel.ScanState, after analyzed: Int)
    async throws -> LibraryModel
  {
    let (model, _) = try modelAndLibrary(of: Fixture.series.photos, holdingAfter: analyzed)
    let scan = Task { await model.scan() }
    try #require(await eventually { model.photosAnalyzed == analyzed })
    if state == .paused { model.pause() } else { model.cancel() }
    await scan.value
    try #require(model.scanState == state)
    return model
  }

  @MainActor @Test(.waitLimit, arguments: [LibraryModel.ScanState.cancelled, .paused])
  func aScanStoppedBeforeItIsCompleteGroupsThePhotosItAnalyzedAsPartialClusters(
    stoppedAs state: LibraryModel.ScanState
  ) async throws {
    // The first seven Photos hold the shots of the series, not the copy.
    let model = try await seriesScanStopped(as: state, after: 7)

    #expect(model.clusters.map(\.id) == [seriesClusters[0]])
    #expect(model.clusters.map(\.tier) == [.similar])
    #expect(model.isPartial)
    #expect(model.photosAnalyzed == 7)
    #expect(model.photosInLibrary == 12)
  }

  @MainActor @Test(.waitLimit)
  func aScanCancelledWithOnePhotoLeftToAnalyzeHasPartialClusters() async throws {
    // The copy of the first Photo was taken after every other Photo but one.
    let model = try await seriesScanStopped(as: .cancelled, after: 11)

    #expect(model.isPartial)
    #expect(model.photosDone == 11)
  }

  @MainActor @Test func aCompleteScanHasNoPartialClusters() async throws {
    let model = try model(of: Fixture.series.photos)

    await model.scan()

    #expect(!model.isPartial)
  }

  @MainActor @Test func beforeTheFirstScanTheModelHasNoPartialClusters() throws {
    #expect(try !model(of: Fixture.series.photos).isPartial)
  }

  @MainActor @Test(.waitLimit)
  func aScanCancelledOnceEveryPhotoHasItsAnalysisHasNoPartialClusters() async throws {
    let photos = Fixture.series.photos
    // Hands out its Photos at once to the first Scan, and to the second only
    // once it is cancelled.
    let library = HeldLibrary(InMemoryPhotoLibrary(photos), letThrough: 1)
    let model = LibraryModel(
      library: library, analyzer: StandInAnalyzer(), store: try await storeScanned(photos))
    await model.scan()

    let scan = Task { await model.scan() }
    try #require(await eventually { model.scanState == .running })
    model.cancel()
    await scan.value

    #expect(model.scanState == .cancelled)
    #expect(model.photosDone == model.photosInLibrary)
    #expect(!model.isPartial)
    #expect(model.clusters.map(\.id) == seriesClusters)
  }

  @MainActor @Test func aScanOfDifferentPhotosFindsNoCluster() async throws {
    let model = try model(of: Fixture.small.photos)

    await model.scan()

    #expect(model.scanState == .complete)
    #expect(model.photosAnalyzed == 12)
    #expect(model.clusters.isEmpty)
  }

  @MainActor @Test func aScanOfAnEmptyLibraryFindsNoCluster() async throws {
    let model = try model(of: [])

    await model.scan()

    #expect(model.scanState == .complete)
    #expect(model.clusters.isEmpty)
  }

  @MainActor @Test func aSecondScanOfTheUnchangedLibraryGroupsItsPhotosFromTheStoredAnalyses()
    async throws
  {
    let (model, _, analyzer, _) = try await scanned(Fixture.copiesFarApart.photos)

    await model.scan()

    #expect(analyzer.calls == 8)
    #expect(model.clusters.map(\.id) == [copiesFarApart])
  }

  @MainActor @Test func aScanLeavesACopyDeletedSinceTheLastScanOutOfItsCluster() async throws {
    let photos = Fixture.copiesFarApart.photos
    let (model, library, _, _) = try await scanned(photos)

    library.change(to: photos.filter { $0.photo.id != "copies-far-apart-copy-1" })
    await model.scan()

    #expect(model.clusters.map(\.id) == [["copies-far-apart-2", "copies-far-apart-copy-2"]])
  }

  @MainActor @Test
  func aClusterOpenedBeforeAScanThatFindsACopyDeletedIsFollowedByItsPhotosStillThere()
    async throws
  {
    let photos = Fixture.copiesFarApart.photos
    let (model, library, _, _) = try await scanned(photos)
    let opened = try #require(model.clusters.first).id

    library.change(to: photos.filter { $0.photo.id != "copies-far-apart-copy-1" })
    await model.scan()

    #expect(
      model.clusters.sharingTheMostPhotos(with: opened)?.id == [
        "copies-far-apart-2", "copies-far-apart-copy-2",
      ])
  }

  @MainActor @Test func aScanFindsNoClusterWhereOnlyOneOfThePhotosCouldBeAnalyzed() async throws {
    let photos = Fixture.copiesFarApart.photos.map { photo in
      photo.photo.id.hasPrefix("copies-far-apart-copy") ? photo.unavailable() : photo
    }
    let model = try model(of: photos)

    await model.scan()

    #expect(model.photosNotAnalyzed == 2)
    #expect(model.clusters.isEmpty)
  }

  @MainActor @Test func theModelHandsOutAPhotosThumbnailForTheScreensAsTheLibraryHasIt()
    async throws
  {
    let copy = Fixture.copiesFarApart.photos[7]
    let (model, library) = try modelAndLibrary(of: [copy])

    let thumbnail = try #require(await model.thumbnail(of: copy.photo))

    #expect(thumbnail.width == 400)
    #expect(thumbnail.height == 300)
    #expect(pixels(of: thumbnail) == pixels(of: try await library.thumbnail(of: copy.photo).image))
  }

  @MainActor @Test func aPhotoWhoseThumbnailDoesNotComeHasNoneForTheScreens() async throws {
    let unavailable = Fixture.copiesFarApart.photos[1].unavailable()
    let model = try model(of: [unavailable])

    #expect(await model.thumbnail(of: unavailable.photo) == nil)
  }

  /// A store in memory that holds the Analyses of a Scan of the Photos.
  @MainActor
  private func storeScanned(_ photos: [GeneratedPhoto]) async throws -> SwiftDataStore {
    let store = try SwiftDataStore()
    try await model(of: photos, store: store).scan()
    return store
  }

  @MainActor @Test func atLaunchTheModelGroupsTheLibrarysPhotosFromTheStoredAnalysesWithoutAScan()
    async throws
  {
    let photos = Fixture.copiesFarApart.photos
    let analyzer = WatchedAnalyzer()
    let (model, library) = try modelAndLibrary(
      of: photos, analyzer: analyzer, store: try await storeScanned(photos))

    await model.groupThePhotosFromTheStoredAnalyses()

    #expect(model.clusters.map(\.id) == [copiesFarApart])
    #expect(model.scanState == .idle)
    #expect(analyzer.calls == 0)
    #expect(library.thumbnailRequests.isEmpty)
  }

  @MainActor @Test func atLaunchTheClustersOfTheLastScanTakeThePlaceOfTheEmptyState() async throws {
    let photos = Fixture.copiesFarApart.photos
    let model = try model(of: photos, store: try await storeScanned(photos))

    await model.groupThePhotosFromTheStoredAnalyses()

    #expect(model.scanState == .idle)
    #expect(!model.showsEmptyState)
  }

  @MainActor @Test func atLaunchAnEmptyStoreLeavesTheEmptyState() async throws {
    let model = try model(of: Fixture.copiesFarApart.photos)

    await model.groupThePhotosFromTheStoredAnalyses()

    #expect(model.showsEmptyState)
  }

  @MainActor @Test func atLaunchAPhotoEditedSinceItsAnalysisTakesNoPartInAnyCluster()
    async throws
  {
    let photos = Fixture.copiesFarApart.photos
    let store = try await storeScanned(photos)
    let edited = photos.map { $0.photo.id == "copies-far-apart-copy-1" ? $0.edited() : $0 }
    let model = try model(of: edited, store: store)

    await model.groupThePhotosFromTheStoredAnalyses()

    #expect(model.clusters.map(\.id) == [["copies-far-apart-2", "copies-far-apart-copy-2"]])
  }

  @MainActor @Test func atLaunchAnEmptyStoreGroupsNoCluster() async throws {
    let model = try model(of: Fixture.copiesFarApart.photos)

    await model.groupThePhotosFromTheStoredAnalyses()

    #expect(model.clusters.isEmpty)
  }

  @MainActor
  @Test(arguments: [LibraryAccess.notYetAsked, .denied, .restricted])
  func atLaunchWithoutAccessTheModelGroupsNothingAndAsksNothing(access: LibraryAccess)
    async throws
  {
    let photos = Fixture.copiesFarApart.photos
    let (model, library) = try modelAndLibrary(
      of: photos, access: access, store: try await storeScanned(photos))

    await model.groupThePhotosFromTheStoredAnalyses()

    #expect(model.clusters.isEmpty)
    #expect(model.access == access)
    #expect(library.fullAccessRequests == 0)
  }

  @MainActor @Test(.waitLimit)
  func aGroupingAtLaunchThatEndsAfterAScansLeavesTheScansClusters() async throws {
    let photos = Fixture.copiesFarApart.photos
    let store = StoreHeldAfterItsFirstReading(try await storeScanned(photos))
    let (model, library) = try modelAndLibrary(of: photos, store: store)
    let launch = Task { await model.groupThePhotosFromTheStoredAnalyses() }
    try #require(await eventually { store.isHolding })

    // The launch read the store before the copy was deleted.
    library.change(to: photos.filter { $0.photo.id != "copies-far-apart-copy-1" })
    await model.scan()
    store.letGo()
    await launch.value

    #expect(model.clusters.map(\.id) == [["copies-far-apart-2", "copies-far-apart-copy-2"]])
  }

  /// The Clusters a Scan leaves that is cancelled before it analyzes a
  /// Photo: at launch the model shows the Cluster of a Scan of the
  /// copies-far-apart Fixture, then the library changes to the Photos given,
  /// with the small Fixture's for the Scan to analyze.
  @MainActor
  private func clustersOfAScanCancelledAfterTheLibraryChanged(to changed: [GeneratedPhoto])
    async throws -> [Cluster]
  {
    let photos = Fixture.copiesFarApart.photos
    let analyzer = WatchedAnalyzer(letThrough: 0)
    let (model, library) = try modelAndLibrary(
      of: photos, analyzer: analyzer, store: try await storeScanned(photos))
    await model.groupThePhotosFromTheStoredAnalyses()
    try #require(model.clusters.map(\.id) == [copiesFarApart])

    library.change(to: changed + Fixture.small.photos)
    let scan = Task { await model.scan() }
    try #require(await eventually { analyzer.calls > 0 })
    model.cancel()
    await scan.value

    try #require(model.scanState == .cancelled)
    return model.clusters
  }

  @MainActor @Test(.waitLimit)
  func aScanCancelledBeforeItIsCompleteLeavesAPhotoItFoundGoneOutOfTheClusters() async throws {
    let gone = "copies-far-apart-copy-1"

    let clusters = try await clustersOfAScanCancelledAfterTheLibraryChanged(
      to: Fixture.copiesFarApart.photos.filter { $0.photo.id != gone })

    #expect(clusters.map(\.id) == [["copies-far-apart-2", "copies-far-apart-copy-2"]])
  }

  @MainActor @Test(.waitLimit)
  func aScanCancelledBeforeItIsCompleteLeavesAPhotoEditedSinceItsAnalysisOutOfTheClusters()
    async throws
  {
    let edited = "copies-far-apart-copy-1"

    let clusters = try await clustersOfAScanCancelledAfterTheLibraryChanged(
      to: Fixture.copiesFarApart.photos.map { $0.photo.id == edited ? $0.edited() : $0 })

    #expect(clusters.map(\.id) == [["copies-far-apart-2", "copies-far-apart-copy-2"]])
  }

  @MainActor @Test(.waitLimit)
  func aScanCancelledWhileItReadsTheLibraryLeavesAPhotoItFoundGoneOutOfTheClusters()
    async throws
  {
    let photos = Fixture.copiesFarApart.photos
    let inMemory = InMemoryPhotoLibrary(photos)
    // Hands out its Photos at once at launch, and to the Scan only once it
    // is cancelled.
    let library = HeldLibrary(inMemory, letThrough: 1)
    let model = LibraryModel(
      library: library, analyzer: StandInAnalyzer(), store: try await storeScanned(photos))
    await model.groupThePhotosFromTheStoredAnalyses()
    try #require(model.clusters.map(\.id) == [copiesFarApart])

    inMemory.change(to: photos.filter { $0.photo.id != "copies-far-apart-copy-1" })
    let scan = Task { await model.scan() }
    try #require(await eventually { model.scanState == .running })
    model.cancel()
    await scan.value

    #expect(model.scanState == .cancelled)
    #expect(model.clusters.map(\.id) == [["copies-far-apart-2", "copies-far-apart-copy-2"]])
  }

  @MainActor @Test(.waitLimit)
  func whileAScanRunsThePhotosItHasYetToAnalyzeCountAmongTheNext20PhotosOfAnother()
    async throws
  {
    // Two shots of the series Fixture's scene, a minute apart, which form a
    // Similar Cluster.
    let scene = GeneratedImage(seed: 40)
    let taken = GeneratedPhoto.firstDate
    let shots = [
      GeneratedPhoto.taken(id: "shot-1", at: taken, image: scene.shot(1)),
      GeneratedPhoto.taken(id: "shot-2", at: taken + 60, image: scene.shot(2)),
    ]
    let analyzer = WatchedAnalyzer(letThrough: 0)
    let (model, library) = try modelAndLibrary(
      of: shots, analyzer: analyzer, store: try await storeScanned(shots))
    await model.groupThePhotosFromTheStoredAnalyses()
    try #require(model.clusters.map(\.id) == [["shot-1", "shot-2"]])

    // Twenty Photos taken between the shots, new to the library, so that the
    // second shot is the 21st Photo after the first.
    let between = (1...20).map { second in
      GeneratedPhoto.taken(
        id: "between-\(second)", at: taken + Double(second),
        image: GeneratedImage(seed: 100 + UInt64(second)))
    }
    library.change(to: [shots[0]] + between + [shots[1]])
    let scan = Task { await model.scan() }
    try #require(await eventually { analyzer.calls > 0 })

    #expect(model.clusters.isEmpty)
    model.cancel()
    await scan.value
  }

  /// A Photo taken a year after the last copy of the copies-far-apart
  /// Fixture, so that the library hands it out after every Photo of it, and
  /// of an image none of them shows.
  private let takenSince: GeneratedPhoto = {
    let taken = GeneratedPhoto.firstDate + 2 * 365 * 86_400
    return GeneratedPhoto(
      Photo(
        id: "taken-since", creationDate: taken, modificationDate: taken,
        pixelSize: PixelSize(width: 4032, height: 3024)),
      image: GeneratedImage(seed: 100))
  }()

  @MainActor
  @Test(
    """
    A Photo that a stopped Scan analyzed again since its edit takes part in the Clusters as it \
    looks since, once that Scan has stopped and while the next one runs
    """,
    .waitLimit, arguments: [LibraryModel.ScanState.paused, .cancelled])
  func aPhotoAStoppedScanAnalyzedAgainTakesPartAsItLooksSinceOnceThatScanHasStopped(
    stoppedAs state: LibraryModel.ScanState
  ) async throws {
    let photos = Fixture.copiesFarApart.photos
    let cropped = "copies-far-apart-copy-1"
    // The analysis of the Photo taken since, by the Scan after the stopped
    // one, is held back.
    let analyzer = WatchedAnalyzer(letThrough: 1)
    // The library hands out the thumbnail of every Photo of the Fixture, and
    // holds back that of the Photo taken since until the Scan stops.
    let (model, library) = try modelAndLibrary(
      of: photos, holdingAfter: photos.count, analyzer: analyzer,
      store: try await storeScanned(photos))
    await model.groupThePhotosFromTheStoredAnalyses()
    try #require(model.clusters.map(\.id) == [copiesFarApart])

    // Cropped so heavily that it shows what no Photo of the Fixture shows.
    library.change(
      to: photos.map {
        $0.photo.id == cropped ? $0.edited().changed(image: GeneratedImage(seed: 101)) : $0
      } + [takenSince])
    let stopped = Task { await model.scan() }
    try #require(await eventually { model.photosAnalyzed == photos.count })
    if state == .paused { model.pause() } else { model.cancel() }
    await stopped.value
    #expect(model.clusters.map(\.id) == [["copies-far-apart-2", "copies-far-apart-copy-2"]])
    let next = Task { state == .paused ? await model.resume() : await model.scan() }
    try #require(await eventually { analyzer.calls == 2 })

    #expect(model.clusters.map(\.id) == [["copies-far-apart-2", "copies-far-apart-copy-2"]])
    analyzer.letGo()
    await next.value
  }
#endif
