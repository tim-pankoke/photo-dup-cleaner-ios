// The Library Model under test runs on the Stand-ins, which exist in debug
// builds only.
#if DEBUG
  import Foundation
  import PhotoDupCleanerCore
  import Testing

  @MainActor @Test(.waitLimit)
  func cancellingARunningScanStopsItAfterSavingEveryAnalysisMadeSoFar() async throws {
    let analyzer = WatchedAnalyzer(letThrough: 5)
    let store = try SwiftDataStore()
    let model = try model(
      of: GeneratedPhoto.distinct(12, idPrefix: "photo"), analyzer: analyzer, store: store)
    let scan = Task { await model.scan() }
    #expect(await eventually { model.photosAnalyzed == 5 })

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

  @MainActor @Test(.waitLimit)
  func aScanStartedAtOnceAfterACancelStartsFromWhatTheCancelledOneSaved() async throws {
    let analyzer = WatchedAnalyzer(letThrough: 5)
    let store = try SwiftDataStore()
    let model = try model(
      of: GeneratedPhoto.distinct(12, idPrefix: "photo"), analyzer: analyzer, store: store)
    let cancelled = Task { await model.scan() }
    #expect(await eventually { model.photosAnalyzed == 5 })
    model.cancel()

    // Started before the cancelled Scan has stopped; the gate holds back its
    // analyses.
    let next = Task { await model.scan() }

    #expect(await eventually { model.scanState == .running && model.photosInLibrary == 12 })
    #expect(model.photosAnalyzed == 5)
    #expect(model.progress == 5.0 / 12.0)
    analyzer.letGo()
    await cancelled.value
    await next.value
    #expect(model.scanState == .complete)
    #expect(model.photosAnalyzed == 12)
    #expect(try await store.analyses().count == 12)
  }

  @MainActor @Test(.waitLimit) func aScanCancelledWhileItReadsTheLibraryAnalyzesNothing()
    async throws
  {
    let library = HeldLibrary(InMemoryPhotoLibrary(GeneratedPhoto.distinct(6, idPrefix: "photo")))
    let analyzer = WatchedAnalyzer()
    let store = try SwiftDataStore()
    let model = LibraryModel(library: library, analyzer: analyzer, store: store)
    let scan = Task { await model.scan() }
    #expect(await eventually { model.scanState == .running })

    model.cancel()
    library.letGo()
    await scan.value

    #expect(model.scanState == .cancelled)
    #expect(model.photosInLibrary == 0)
    #expect(model.photosAnalyzed == 0)
    #expect(model.progress == nil)
    #expect(analyzer.calls == 0)
    #expect(try await store.analyses() == [])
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
    let analyzer = WatchedAnalyzer(letThrough: 5)
    let store = try SwiftDataStore()
    let model = try model(
      of: GeneratedPhoto.distinct(12, idPrefix: "photo"), analyzer: analyzer, store: store)
    let scan = Task { await model.scan() }
    #expect(await eventually { model.photosAnalyzed == 5 })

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
  func resumingAPausedScanContinuesWhereItStoppedAndCompletes() async throws {
    let analyzer = WatchedAnalyzer(letThrough: 5)
    let store = try SwiftDataStore()
    let library = InMemoryPhotoLibrary(GeneratedPhoto.distinct(12, idPrefix: "photo"))
    let model = LibraryModel(library: library, analyzer: analyzer, store: store)
    let scan = Task { await model.scan() }
    #expect(await eventually { model.photosAnalyzed == 5 })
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
    let analyzer = WatchedAnalyzer(letThrough: 5)
    let model = try model(of: GeneratedPhoto.distinct(12, idPrefix: "photo"), analyzer: analyzer)
    let paused = Task { await model.scan() }
    #expect(await eventually { model.photosAnalyzed == 5 })
    model.pause()

    // Resumed before the paused Scan has stopped, as when the User comes
    // straight back; the gate holds back its analyses.
    let resumed = Task { await model.resume() }

    #expect(await eventually { model.scanState == .running && model.photosInLibrary == 12 })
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
    let analyzer = WatchedAnalyzer(letThrough: 2)
    let model = try model(of: GeneratedPhoto.distinct(6, idPrefix: "photo"), analyzer: analyzer)
    let scan = Task { await model.scan() }
    #expect(await eventually { model.photosAnalyzed == 2 })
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
    let analyzer = WatchedAnalyzer(letThrough: 2)
    let model = try model(of: GeneratedPhoto.distinct(6, idPrefix: "photo"), analyzer: analyzer)
    let scan = Task { await model.scan() }
    #expect(await eventually { model.photosAnalyzed == 2 })
    model.cancel()
    await scan.value
    analyzer.letGo()
    let callsBefore = analyzer.calls

    await model.resume()

    #expect(model.scanState == .cancelled)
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
    let analyzer = WatchedAnalyzer(letThrough: stoppedAt)
    let store = try SwiftDataStore()
    // Small, so that their thumbnails are quick to draw.
    let photos = GeneratedPhoto.distinct(
      250, idPrefix: "photo", pixelSize: PixelSize(width: 64, height: 48))
    let library = InMemoryPhotoLibrary(photos)
    let model = LibraryModel(library: library, analyzer: analyzer, store: store)
    let cancelled = Task { await model.scan() }
    #expect(await eventually { model.photosAnalyzed == stoppedAt })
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
