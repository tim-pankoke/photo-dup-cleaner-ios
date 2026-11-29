// The Library Model under test runs on the Stand-ins, which exist in debug
// builds only.
#if DEBUG
  import Foundation
  import PhotoDupCleanerCore
  import Testing

  @MainActor @Test func beforeTheFirstScanTheModelIsIdleAndHasCountedNothing() throws {
    let model = try model(of: GeneratedPhoto.distinct(6, idPrefix: "photo"))

    #expect(model.scanState == .idle)
    #expect(model.photosInLibrary == 0)
    #expect(model.photosAnalyzed == 0)
    #expect(model.progress == nil)
  }

  @MainActor @Test func aScanAnalyzesEveryPhotoOfTheLibrary() async throws {
    let model = try model(of: GeneratedPhoto.distinct(6, idPrefix: "photo"))

    await model.scan()

    #expect(model.scanState == .complete)
    #expect(model.photosInLibrary == 6)
    #expect(model.photosAnalyzed == 6)
    #expect(model.progress == nil)
  }

  @MainActor @Test func aScanOfAnEmptyLibraryCompletesWithNothingAnalyzed() async throws {
    let store = try SwiftDataStore()
    let model = try model(of: [], store: store)

    await model.scan()

    #expect(model.scanState == .complete)
    #expect(model.photosInLibrary == 0)
    #expect(model.photosAnalyzed == 0)
    #expect(model.progress == nil)
    #expect(try await store.analyses() == [])
  }

  @MainActor @Test func aScanSavesTheAnalysisOfEveryPhoto() async throws {
    let store = try SwiftDataStore()
    let model = try model(of: GeneratedPhoto.distinct(6, idPrefix: "photo"), store: store)

    await model.scan()

    #expect(
      try await store.analyses().map(\.photoID) == [
        "photo-1", "photo-2", "photo-3", "photo-4", "photo-5", "photo-6",
      ])
  }

  @MainActor @Test func anAnalysisHoldsItsPhotoWhatTheAnalyzerFoundTheVersionAndWhenItWasMade()
    async throws
  {
    let created = GeneratedPhoto.firstDate
    let edited = Photo(
      id: "edited", creationDate: created, modificationDate: created + 86_400,
      pixelSize: PixelSize(width: 4032, height: 3024), isEdited: true)
    let library = InMemoryPhotoLibrary([GeneratedPhoto(edited, image: GeneratedImage(seed: 7))])
    let store = try SwiftDataStore()
    let model = LibraryModel(library: library, analyzer: StandInAnalyzer(), store: store)
    let expectedFindings = try await StandInAnalyzer().analyze(
      try await library.thumbnail(of: edited))

    let before = Date.now
    await model.scan()
    let after = Date.now

    let analysis = try #require(try await store.analyses().first)
    #expect(analysis.photoID == "edited")
    #expect(analysis.photoModificationDate == created + 86_400)
    #expect(analysis.version == 1)
    #expect(analysis.findings == expectedFindings)
    #expect((before...after).contains(analysis.madeAt))
  }

  @MainActor @Test func aScanAnalyzesUpToFourPhotosAtOnce() async throws {
    let analyzer = WatchedAnalyzer(duration: .milliseconds(20))
    let model = try model(of: GeneratedPhoto.distinct(12, idPrefix: "photo"), analyzer: analyzer)

    await model.scan()

    #expect(analyzer.mostAtOnce == 4)
    #expect(model.photosAnalyzed == 12)
  }

  @MainActor @Test func aScanAnalyzesOffTheMainActor() async throws {
    let analyzer = WatchedAnalyzer()
    let model = try model(of: GeneratedPhoto.distinct(6, idPrefix: "photo"), analyzer: analyzer)

    await model.scan()

    #expect(analyzer.analysesOnTheMainThread == 0)
    #expect(model.photosAnalyzed == 6)
  }

  @MainActor @Test(.waitLimit) func aRunningScanCountsEachPhotoAsItsAnalysisCompletes()
    async throws
  {
    let analyzer = WatchedAnalyzer(letThrough: 5)
    let model = try model(of: GeneratedPhoto.distinct(12, idPrefix: "photo"), analyzer: analyzer)

    let scan = Task { await model.scan() }

    #expect(await eventually { model.photosAnalyzed == 5 })
    #expect(model.scanState == .running)
    #expect(model.photosInLibrary == 12)
    analyzer.letGo()
    await scan.value
    #expect(model.scanState == .complete)
    #expect(model.photosAnalyzed == 12)
  }

  @MainActor @Test(.waitLimit) func aRunningScanPublishesItsProgressAsTheShareOfPhotosAnalyzed()
    async throws
  {
    let analyzer = WatchedAnalyzer(letThrough: 3)
    let model = try model(of: GeneratedPhoto.distinct(12, idPrefix: "photo"), analyzer: analyzer)

    let scan = Task { await model.scan() }

    #expect(await eventually { model.photosAnalyzed == 3 })
    #expect(model.progress == 0.25)
    analyzer.letGo()
    await scan.value
  }

  @MainActor @Test(.waitLimit)
  func aRunningScanThatHasReadTheLibraryButAnalyzedNothingHasProgressZero()
    async throws
  {
    let analyzer = WatchedAnalyzer(letThrough: 0)
    let model = try model(of: GeneratedPhoto.distinct(12, idPrefix: "photo"), analyzer: analyzer)

    let scan = Task { await model.scan() }

    #expect(await eventually { model.photosInLibrary == 12 })
    #expect(model.photosAnalyzed == 0)
    #expect(model.progress == 0)
    analyzer.letGo()
    await scan.value
  }

  @MainActor @Test(.waitLimit) func aScanShowsNoProgressAndNoCountWhileItReadsTheLibrary()
    async throws
  {
    let library = HeldLibrary(InMemoryPhotoLibrary(GeneratedPhoto.distinct(6, idPrefix: "photo")))
    let model = LibraryModel(
      library: library, analyzer: StandInAnalyzer(), store: try SwiftDataStore())

    let scan = Task { await model.scan() }

    #expect(await eventually { model.scanState == .running })
    #expect(model.progress == nil)
    #expect(model.photosInLibrary == 0)
    library.letGo()
    await scan.value
    #expect(model.photosInLibrary == 6)
  }

  @MainActor @Test(.waitLimit) func aSecondScanShowsNoCountOfTheFirstWhileItReadsTheLibrary()
    async throws
  {
    let library = HeldLibrary(
      InMemoryPhotoLibrary(GeneratedPhoto.distinct(6, idPrefix: "photo")), letThrough: 1)
    let model = LibraryModel(
      library: library, analyzer: StandInAnalyzer(), store: try SwiftDataStore())
    await model.scan()

    let second = Task { await model.scan() }

    #expect(await eventually { model.scanState == .running })
    #expect(model.progress == nil)
    #expect(model.photosInLibrary == 0)
    #expect(model.photosAnalyzed == 0)
    library.letGo()
    await second.value
    #expect(model.photosInLibrary == 6)
  }

  @MainActor
  @Test(
    "A Scan saves its Analyses in batches of 100, and the rest when it ends", .waitLimit,
    arguments: [(99, 0), (100, 100), (101, 100), (200, 200)])
  func aScanSavesItsAnalysesInBatchesOf100(analyzed: Int, saved: Int) async throws {
    let analyzer = WatchedAnalyzer(letThrough: analyzed)
    let store = try SwiftDataStore()
    // Small, so that their thumbnails are quick to draw.
    let photos = GeneratedPhoto.distinct(
      250, idPrefix: "photo", pixelSize: PixelSize(width: 64, height: 48))
    let model = try model(of: photos, analyzer: analyzer, store: store)

    let scan = Task { await model.scan() }

    #expect(await eventually { model.photosAnalyzed == analyzed })
    #expect(try await eventually { try await store.analyses().count == saved })
    // Held back, the Scan saves nothing more.
    try await Task.sleep(for: .milliseconds(100))
    #expect(try await store.analyses().count == saved)
    analyzer.letGo()
    await scan.value
    #expect(try await store.analyses().count == 250)
  }

  @MainActor @Test(.waitLimit) func aScanStartedWhileOneRunsStartsNoOther() async throws {
    let analyzer = WatchedAnalyzer(letThrough: 2)
    let library = InMemoryPhotoLibrary(GeneratedPhoto.distinct(6, idPrefix: "photo"))
    let model = LibraryModel(library: library, analyzer: analyzer, store: try SwiftDataStore())
    let first = Task { await model.scan() }
    #expect(await eventually { model.photosAnalyzed == 2 })

    let second = Task { await model.scan() }
    // Gives the second start the main actor, which it would use to begin.
    try await Task.sleep(for: .milliseconds(50))

    #expect(model.photosAnalyzed == 2)
    analyzer.letGo()
    await first.value
    await second.value
    #expect(model.scanState == .complete)
    #expect(model.photosAnalyzed == 6)
    #expect(library.thumbnailRequests.count == 6)
  }

  @MainActor @Test func aPhotoWhoseThumbnailDoesNotComeGetsNoAnalysisAndTheScanGoesOn() async throws
  {
    let store = try SwiftDataStore()
    let stranger = GeneratedPhoto.distinct(1, idPrefix: "stranger")[0].photo
    let library = HandingOutAStranger(
      library: InMemoryPhotoLibrary(GeneratedPhoto.distinct(3, idPrefix: "photo")),
      stranger: stranger)
    let model = LibraryModel(library: library, analyzer: StandInAnalyzer(), store: store)

    await model.scan()

    #expect(model.scanState == .complete)
    #expect(model.photosInLibrary == 4)
    #expect(model.photosAnalyzed == 3)
    #expect(try await store.analyses().map(\.photoID) == ["photo-1", "photo-2", "photo-3"])
  }

  @MainActor @Test func aScanWhoseAnalyzerFailsForEveryPhotoCompletesWithNothingAnalyzed()
    async throws
  {
    let store = try SwiftDataStore()
    let model = try model(
      of: GeneratedPhoto.distinct(3, idPrefix: "photo"), analyzer: FailingAnalyzer(), store: store)

    await model.scan()

    #expect(model.scanState == .complete)
    #expect(model.photosAnalyzed == 0)
    #expect(try await store.analyses() == [])
  }

  @MainActor @Test func aScanWhoseAnalysesCannotBeSavedStillAnalyzesEveryPhoto() async throws {
    let model = try model(of: GeneratedPhoto.distinct(3, idPrefix: "photo"), store: FailingStore())

    await model.scan()

    #expect(model.scanState == .complete)
    #expect(model.photosAnalyzed == 3)
  }

  @MainActor @Test func aScanNeverReadsAHiddenPhoto() async throws {
    let library = InMemoryPhotoLibrary(Fixture.small.photos)
    let store = try SwiftDataStore()
    let model = LibraryModel(library: library, analyzer: StandInAnalyzer(), store: store)
    let hidden = Set(Fixture.small.photos.filter(\.isHidden).map(\.photo.id))

    await model.scan()

    #expect(model.photosInLibrary == 12)
    #expect(model.photosAnalyzed == 12)
    #expect(try await store.analyses().filter { hidden.contains($0.photoID) }.isEmpty)
    #expect(library.thumbnailRequests.filter(hidden.contains).isEmpty)
    #expect(library.thumbnailRequests.count == 12)
  }

  @MainActor @Test func aSecondScanKeepsOneAnalysisPerPhoto() async throws {
    let store = try SwiftDataStore()
    let model = try model(of: GeneratedPhoto.distinct(3, idPrefix: "photo"), store: store)

    await model.scan()
    await model.scan()

    #expect(model.scanState == .complete)
    #expect(model.photosAnalyzed == 3)
    #expect(try await store.analyses().map(\.photoID) == ["photo-1", "photo-2", "photo-3"])
  }

  @MainActor @Test(.waitLimit) func theScreenStaysAwakeWhileAScanRunsAndNotOnceItIsCancelled()
    async throws
  {
    let analyzer = WatchedAnalyzer(letThrough: 2)
    let model = try model(of: GeneratedPhoto.distinct(6, idPrefix: "photo"), analyzer: analyzer)
    #expect(!model.keepsScreenAwake)

    let scan = Task { await model.scan() }
    #expect(await eventually { model.photosAnalyzed == 2 })
    #expect(model.keepsScreenAwake)
    model.cancel()

    #expect(!model.keepsScreenAwake)
    await scan.value
    #expect(!model.keepsScreenAwake)
    analyzer.letGo()
  }

  @MainActor @Test(.waitLimit) func theScreenStaysAwakeWhileAScanRunsAgainAfterAPause()
    async throws
  {
    let analyzer = WatchedAnalyzer(letThrough: 2)
    let model = try model(of: GeneratedPhoto.distinct(6, idPrefix: "photo"), analyzer: analyzer)
    let scan = Task { await model.scan() }
    #expect(await eventually { model.photosAnalyzed == 2 })

    model.pause()
    #expect(!model.keepsScreenAwake)
    await scan.value
    let resumed = Task { await model.resume() }
    #expect(await eventually { model.scanState == .running })
    #expect(model.keepsScreenAwake)
    analyzer.letGo()
    await resumed.value

    #expect(model.scanState == .complete)
    #expect(!model.keepsScreenAwake)
  }

  @MainActor @Test func aSecondScanOfAnUnchangedLibraryAnalyzesNoPhotoAndCompletes() async throws {
    let analyzer = WatchedAnalyzer()
    let library = InMemoryPhotoLibrary(GeneratedPhoto.distinct(6, idPrefix: "photo"))
    let model = LibraryModel(library: library, analyzer: analyzer, store: try SwiftDataStore())
    await model.scan()
    #expect(analyzer.calls == 6)

    await model.scan()

    #expect(analyzer.calls == 6)
    #expect(library.thumbnailRequests.count == 6)
    #expect(model.scanState == .complete)
    #expect(model.photosInLibrary == 6)
    #expect(model.photosAnalyzed == 6)
    #expect(model.progress == nil)
  }

  @MainActor @Test func aScanOnTheStoreOfAnEarlierLaunchAnalyzesNoPhotoTheStoreHoldsAnAnalysisOf()
    async throws
  {
    let store = try SwiftDataStore()
    let photos = GeneratedPhoto.distinct(6, idPrefix: "photo")
    await LibraryModel(
      library: InMemoryPhotoLibrary(Array(photos.prefix(4))), analyzer: StandInAnalyzer(),
      store: store
    ).scan()
    let analyzer = WatchedAnalyzer()
    let library = InMemoryPhotoLibrary(photos)
    let model = LibraryModel(library: library, analyzer: analyzer, store: store)

    await model.scan()

    #expect(analyzer.calls == 2)
    #expect(library.thumbnailRequests == ["photo-5", "photo-6"])
    #expect(model.photosAnalyzed == 6)
    #expect(try await store.analyses().count == 6)
  }
#endif
