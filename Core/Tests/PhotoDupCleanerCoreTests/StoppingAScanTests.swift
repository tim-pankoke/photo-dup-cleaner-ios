// The Library Model under test runs on the Stand-ins, which exist in debug
// builds only.
#if DEBUG
  import Foundation
  import PhotoDupCleanerCore
  import Testing

  @MainActor @Test(.waitLimit)
  func cancellingARunningScanStopsItAfterSavingEveryAnalysisMadeSoFar() async throws {
    let store = try SwiftDataStore()
    let (model, analyzer, scan) = try await scanCaught(
      after: 5, of: GeneratedPhoto.distinct(12, idPrefix: "photo"), store: store)

    model.cancel()
    #expect(model.scanState == .cancelled)
    await scan.value

    #expect(model.scanState == .cancelled)
    #expect(model.photosInLibrary == 12)
    #expect(model.photosAnalyzed == 5)
    #expect(model.progress == nil)
    #expect(try await store.analyses().count == 5)
    // Let go, the analyses held back analyze nothing more for the stopped Scan.
    analyzer.letGo()
    try await Task.sleep(for: .milliseconds(50))
    #expect(model.photosAnalyzed == 5)
    #expect(try await store.analyses().count == 5)
  }

  @MainActor
  @Test(
    "A paused or cancelled Scan saves what it analyzed at once, before the analyses under way end",
    .waitLimit, arguments: [LibraryModel.ScanState.paused, .cancelled])
  func aStoppedScanSavesWhatItAnalyzedAtOnce(stoppedAs state: LibraryModel.ScanState)
    async throws
  {
    let store = try SwiftDataStore()
    // The analyses held back go on through the stop, as a thumbnail that
    // comes over the network may, until the test lets them go.
    let (model, analyzer, scan) = try await scanCaught(
      after: 5, of: GeneratedPhoto.distinct(12, idPrefix: "photo"), store: store,
      holdingThroughAStop: true)

    if state == .paused { model.pause() } else { model.cancel() }

    #expect(try await eventually { try await store.analyses().count == 5 })
    #expect(model.scanState == state)
    analyzer.letGo()
    await scan.value
    #expect(try await store.analyses().count == 5)
  }

  @MainActor @Test(.waitLimit)
  func cancellingSavesAnAnalysisMadeBeforeTheCancelThatTheScanHadNotYetCounted() async throws {
    let store = try SwiftDataStore()
    let (model, analyzer, scan) = try await scanCaught(
      after: 5, of: GeneratedPhoto.distinct(12, idPrefix: "photo"), store: store)

    // The sixth Analysis is made while the main actor, where the Scan counts
    // it, is busy until the cancel.
    analyzer.letOneMoreThrough()
    holdingTheMainActor(until: { analyzer.finished == 6 })
    model.cancel()
    await scan.value

    #expect(model.scanState == .cancelled)
    #expect(model.photosAnalyzed == 6)
    #expect(try await store.analyses().count == 6)
    analyzer.letGo()
  }

  @MainActor @Test(.waitLimit)
  func aScanStartedAtOnceAfterACancelStartsFromWhatTheCancelledOneSaved() async throws {
    let store = try SwiftDataStore()
    let (model, analyzer, cancelled) = try await scanCaught(
      after: 5, of: GeneratedPhoto.distinct(12, idPrefix: "photo"), store: store)
    model.cancel()

    // Started before the cancelled Scan has stopped; the gate holds back its
    // analyses.
    let next = Task { await model.scan() }

    // A progress shows that the next Scan has read the library.
    #expect(await eventually { model.progress != nil })
    #expect(model.scanState == .running)
    #expect(model.photosInLibrary == 12)
    #expect(model.photosAnalyzed == 5)
    #expect(model.progress == 5.0 / 12.0)
    analyzer.letGo()
    await cancelled.value
    await next.value
    #expect(model.scanState == .complete)
    #expect(model.photosAnalyzed == 12)
    #expect(try await store.analyses().count == 12)
  }

  @MainActor @Test(.waitLimit)
  func aScanCancelledWhileItReadsTheLibraryAnalyzesNothingAndCountsWhatItRead() async throws {
    let store = try SwiftDataStore()
    let photos = GeneratedPhoto.distinct(6, idPrefix: "photo")
    await LibraryModel(
      library: InMemoryPhotoLibrary(Array(photos.prefix(4))), analyzer: StandInAnalyzer(),
      store: store
    ).scan()
    let library = HeldLibrary(InMemoryPhotoLibrary(photos))
    let analyzer = WatchedAnalyzer()
    let model = LibraryModel(library: library, analyzer: analyzer, store: store)
    let scan = Task { await model.scan() }
    #expect(await eventually { model.scanState == .running })

    model.cancel()
    library.letGo()
    await scan.value

    #expect(model.scanState == .cancelled)
    #expect(model.photosInLibrary == 6)
    #expect(model.photosAnalyzed == 4)
    #expect(model.progress == nil)
    #expect(analyzer.calls == 0)
    #expect(try await store.analyses().count == 4)
  }

  @MainActor @Test func cancellingWithoutARunningScanDoesNothing() async throws {
    let model = try model(of: GeneratedPhoto.distinct(3, idPrefix: "photo"))

    model.cancel()
    #expect(model.scanState == .idle)
    await model.scan()
    model.cancel()

    #expect(model.scanState == .complete)
    #expect(model.photosAnalyzed == 3)
  }

  @MainActor @Test(.waitLimit)
  func pausingARunningScanStopsItAfterSavingWhatItAnalyzed() async throws {
    let store = try SwiftDataStore()
    let (model, analyzer, scan) = try await scanCaught(
      after: 5, of: GeneratedPhoto.distinct(12, idPrefix: "photo"), store: store)

    model.pause()
    #expect(model.scanState == .paused)
    await scan.value

    #expect(model.scanState == .paused)
    #expect(model.photosInLibrary == 12)
    #expect(model.photosAnalyzed == 5)
    #expect(model.progress == nil)
    #expect(try await store.analyses().count == 5)
    analyzer.letGo()
  }

  @MainActor @Test(.waitLimit)
  func waitingForAPausedScanReturnsOnceItHasStoppedAfterSavingWhatItAnalyzed() async throws {
    let store = try SwiftDataStore()
    let (model, analyzer, _) = try await scanCaught(
      after: 5, of: GeneratedPhoto.distinct(12, idPrefix: "photo"), store: store,
      holdingThroughAStop: true)
    model.pause()
    var stopped = false

    let waiting = Task {
      await model.waitUntilTheScanStops()
      stopped = true
    }
    // Gives the wait the main actor, which it would use to return.
    try await Task.sleep(for: .milliseconds(50))

    #expect(!stopped)
    analyzer.letGo()
    await waiting.value
    #expect(stopped)
    #expect(model.scanState == .paused)
    #expect(try await store.analyses().count == 5)
  }

  @MainActor @Test(.waitLimit) func waitingForAScanWithoutOneReturnsAtOnce() async throws {
    let model = try model(of: GeneratedPhoto.distinct(3, idPrefix: "photo"))

    await model.waitUntilTheScanStops()

    #expect(model.scanState == .idle)
  }

  @MainActor @Test(.waitLimit)
  func resumingAPausedScanContinuesWhereItStoppedAndCompletes() async throws {
    let store = try SwiftDataStore()
    let library = InMemoryPhotoLibrary(GeneratedPhoto.distinct(12, idPrefix: "photo"))
    let (model, analyzer, scan) = try await scanCaught(after: 5, in: library, store: store)
    model.pause()
    await scan.value
    let saved = Set(try await store.analyses().map(\.photoID))
    let requestsBefore = library.thumbnailRequests.count
    analyzer.letGo()

    await model.resume()

    #expect(model.scanState == .complete)
    #expect(model.photosAnalyzed == 12)
    let requested = library.thumbnailRequests.dropFirst(requestsBefore)
    #expect(requested.count == 7)
    #expect(Set(requested).isDisjoint(with: saved))
    #expect(try await store.analyses().count == 12)
  }

  @MainActor @Test(.waitLimit)
  func aScanResumedAtOnceAfterAPauseStartsFromWhatThePausedOneSaved() async throws {
    let (model, analyzer, paused) = try await scanCaught(
      after: 5, of: GeneratedPhoto.distinct(12, idPrefix: "photo"))
    model.pause()

    // Resumed before the paused Scan has stopped, as when the User comes
    // straight back; the gate holds back its analyses.
    let resumed = Task { await model.resume() }

    // A progress shows that the resumed Scan has read the library.
    #expect(await eventually { model.progress != nil })
    #expect(model.scanState == .running)
    #expect(model.photosAnalyzed == 5)
    analyzer.letGo()
    await paused.value
    await resumed.value
    #expect(model.scanState == .complete)
    #expect(model.photosAnalyzed == 12)
  }

  @MainActor @Test func pausingWithoutARunningScanDoesNothing() async throws {
    let model = try model(of: GeneratedPhoto.distinct(3, idPrefix: "photo"))

    model.pause()
    #expect(model.scanState == .idle)
    await model.scan()
    model.pause()

    #expect(model.scanState == .complete)
  }

  @MainActor @Test(.waitLimit) func pausingACancelledScanKeepsItCancelled() async throws {
    let (model, analyzer, scan) = try await scanCaught(
      after: 2, of: GeneratedPhoto.distinct(6, idPrefix: "photo"))
    model.cancel()
    await scan.value

    model.pause()

    #expect(model.scanState == .cancelled)
    analyzer.letGo()
  }

  @MainActor @Test func resumingWithoutAPausedScanStartsNone() async throws {
    let analyzer = WatchedAnalyzer()
    let model = try model(of: GeneratedPhoto.distinct(3, idPrefix: "photo"), analyzer: analyzer)

    await model.resume()

    #expect(model.scanState == .idle)
    #expect(analyzer.calls == 0)
  }

  @MainActor @Test(.waitLimit) func resumingACancelledScanStartsNone() async throws {
    let (model, analyzer, scan) = try await scanCaught(
      after: 2, of: GeneratedPhoto.distinct(6, idPrefix: "photo"))
    model.cancel()
    await scan.value
    analyzer.letGo()
    let callsBefore = analyzer.calls

    await model.resume()

    #expect(model.scanState == .cancelled)
    #expect(model.photosAnalyzed == 2)
    #expect(analyzer.calls == callsBefore)
  }

  @MainActor @Test func aScanCanStartBeforeTheFirstAndOnceOneIsComplete() async throws {
    let model = try model(of: GeneratedPhoto.distinct(3, idPrefix: "photo"))
    #expect(model.canStartScan)

    await model.scan()

    #expect(model.canStartScan)
  }

  @MainActor @Test(.waitLimit) func noScanCanStartWhileOneRuns() async throws {
    let (model, analyzer, scan) = try await scanCaught(
      after: 2, of: GeneratedPhoto.distinct(6, idPrefix: "photo"))

    #expect(!model.canStartScan)
    analyzer.letGo()
    await scan.value
  }

  @MainActor @Test(.waitLimit) func aScanCanStartOnceOneIsCancelled() async throws {
    let (model, analyzer, scan) = try await scanCaught(
      after: 2, of: GeneratedPhoto.distinct(6, idPrefix: "photo"))

    model.cancel()

    #expect(model.canStartScan)
    analyzer.letGo()
    await scan.value
  }

  @MainActor @Test(.waitLimit) func noScanCanStartWhileOneIsPausedSinceTheAppsReturnResumesIt()
    async throws
  {
    let (model, analyzer, paused) = try await scanCaught(
      after: 2, of: GeneratedPhoto.distinct(6, idPrefix: "photo"))
    model.pause()
    await paused.value
    analyzer.letGo()
    let callsBefore = analyzer.calls

    #expect(!model.canStartScan)
    await model.scan()

    #expect(model.scanState == .paused)
    #expect(model.photosAnalyzed == 2)
    #expect(analyzer.calls == callsBefore)
  }

  @MainActor
  @Test(
    "A Scan after one stopped at 99, 100 or 101 Photos analyzes exactly the rest", .waitLimit,
    arguments: [99, 100, 101])
  func aScanAfterACancelledOneAnalyzesExactlyThePhotosWithoutAnAnalysis(stoppedAt: Int)
    async throws
  {
    let store = try SwiftDataStore()
    // Small, so that their thumbnails are quick to draw.
    let photos = GeneratedPhoto.distinct(
      250, idPrefix: "photo", pixelSize: PixelSize(width: 64, height: 48))
    let library = InMemoryPhotoLibrary(photos)
    let (model, analyzer, cancelled) = try await scanCaught(
      after: stoppedAt, in: library, store: store)
    model.cancel()
    await cancelled.value
    let saved = Set(try await store.analyses().map(\.photoID))
    #expect(saved.count == stoppedAt)
    let requestsBefore = library.thumbnailRequests.count
    let callsBefore = analyzer.calls

    analyzer.letGo()
    await model.scan()

    let requested = library.thumbnailRequests.dropFirst(requestsBefore)
    #expect(requested.count == 250 - stoppedAt)
    #expect(Set(requested) == Set(photos.map(\.photo.id)).subtracting(saved))
    #expect(analyzer.calls - callsBefore == 250 - stoppedAt)
    #expect(model.scanState == .complete)
    #expect(model.photosAnalyzed == 250)
    #expect(try await store.analyses().count == 250)
  }
#endif
