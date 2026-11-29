// The Library Model under test runs on the Stand-ins, which exist in debug
// builds only.
#if DEBUG
  import PhotoDupCleanerCore
  import Testing

  @MainActor @Test
  func aPhotoWhoseThumbnailDoesNotComeEvenWithNetworkAccessIsCountedAsNotAnalyzedAndTheScanGoesOn()
    async throws
  {
    let store = try SwiftDataStore()
    let photos = GeneratedPhoto.distinct(4, idPrefix: "photo")
    let model = try model(
      of: [photos[0], photos[1].unavailable(), photos[2], photos[3]], store: store)

    await model.scan()

    #expect(model.scanState == .complete)
    #expect(model.photosInLibrary == 4)
    #expect(model.photosAnalyzed == 3)
    #expect(model.photosNotAnalyzed == 1)
    #expect(model.photosFetchedFromICloud == 0)
    #expect(try await store.analyses().map(\.photoID) == ["photo-1", "photo-3", "photo-4"])
  }

  @MainActor @Test
  func aPhotoTheAnalyzerCannotAnalyzeIsCountedAsNotAnalyzedAndTheScanGoesOn() async throws {
    let store = try SwiftDataStore()
    let photos = GeneratedPhoto.distinct(4, idPrefix: "photo")
    let model = try model(
      of: [photos[0], photos[1], photos[2].unanalyzable(), photos[3]], store: store)

    await model.scan()

    #expect(model.scanState == .complete)
    #expect(model.photosAnalyzed == 3)
    #expect(model.photosNotAnalyzed == 1)
    #expect(try await store.analyses().map(\.photoID) == ["photo-1", "photo-2", "photo-4"])
  }

  @MainActor @Test func aScanWhoseAnalyzerFailsForEveryPhotoCountsEachAsNotAnalyzed() async throws {
    let store = try SwiftDataStore()
    let model = try model(
      of: GeneratedPhoto.distinct(3, idPrefix: "photo"), analyzer: FailingAnalyzer(), store: store)

    await model.scan()

    #expect(model.scanState == .complete)
    #expect(model.photosAnalyzed == 0)
    #expect(model.photosNotAnalyzed == 3)
    #expect(try await store.analyses() == [])
  }

  @MainActor @Test func aScanInWhichEveryPhotoIsAnalyzedCountsNoneAsNotAnalyzed() async throws {
    let model = try model(of: GeneratedPhoto.distinct(4, idPrefix: "photo"))

    await model.scan()

    #expect(model.photosNotAnalyzed == 0)
  }

  @MainActor @Test func theNextScanAnalyzesAPhotoWhoseThumbnailCameNeitherTimeOnceItComes()
    async throws
  {
    let photos = GeneratedPhoto.distinct(3, idPrefix: "photo")
    let (model, library, _, store) = try await scanned([
      photos[0], photos[1].unavailable(), photos[2],
    ])
    #expect(model.photosNotAnalyzed == 1)

    // As once the iPhone is online again.
    library.change(to: [photos[0], photos[1].onlyInICloud(), photos[2]])
    let requestsBefore = library.thumbnailRequests.count
    await model.scan()

    #expect(Set(library.thumbnailRequests.dropFirst(requestsBefore)) == ["photo-2"])
    #expect(model.photosAnalyzed == 3)
    #expect(model.photosNotAnalyzed == 0)
    #expect(model.photosFetchedFromICloud == 1)
    #expect(try await store.analyses().map(\.photoID) == ["photo-1", "photo-2", "photo-3"])
  }

  @MainActor @Test func theNextScanTriesAgainAPhotoTheAnalyzerCouldNotAnalyze() async throws {
    let photos = GeneratedPhoto.distinct(3, idPrefix: "photo")
    let analyzer = WatchedAnalyzer()
    let model = try model(of: [photos[0], photos[1].unanalyzable(), photos[2]], analyzer: analyzer)
    await model.scan()
    #expect(analyzer.calls == 3)

    await model.scan()

    #expect(analyzer.calls == 4)
    #expect(model.photosAnalyzed == 2)
    #expect(model.photosNotAnalyzed == 1)
  }

  @MainActor @Test(.waitLimit)
  func aRunningScanCountsAPhotoThatFailedAsDoneInItsProgress() async throws {
    let photos = GeneratedPhoto.distinct(4, idPrefix: "photo")
    let library = InMemoryPhotoLibrary([photos[0].unavailable(), photos[1], photos[2], photos[3]])

    let (model, analyzer, scan) = try await scanCaught(after: 1, in: library)

    #expect(await eventually { model.photosNotAnalyzed == 1 })
    #expect(model.progress == 0.5)
    analyzer.letGo()
    await scan.value
  }

  @MainActor @Test(.waitLimit)
  func aStoppedScanCountsNoPhotoWhoseAnalysisTheStopCutShortAsNotAnalyzed() async throws {
    let store = try SwiftDataStore()
    let (model, analyzer, scan) = try await scanCaught(
      after: 2, of: GeneratedPhoto.distinct(6, idPrefix: "photo"), store: store)

    model.cancel()
    await scan.value

    #expect(model.photosAnalyzed == 2)
    #expect(model.photosNotAnalyzed == 0)
    analyzer.letGo()
  }

  @MainActor @Test(.waitLimit)
  func aStoppedScanAsksForNoThumbnailWithNetworkAccess() async throws {
    let photos = GeneratedPhoto.distinct(6, idPrefix: "photo")
    // Each thumbnail takes long enough that the cancel comes while the Scan
    // waits for the first ones from the iPhone.
    let (model, library) = try modelAndLibrary(
      of: photos.map { $0.onlyInICloud() }, pace: .seconds(60))
    let scan = Task { await model.scan() }
    #expect(await eventually { library.thumbnailRequests.count == 4 })

    model.cancel()
    await scan.value

    #expect(library.thumbnailRequestsWithNetworkAccess == [])
    #expect(model.photosNotAnalyzed == 0)
    #expect(model.photosFetchedFromICloud == 0)
  }

  @MainActor @Test
  func aPhotoWhoseThumbnailComesOnlyWithNetworkAccessIsAnalyzedAndCountedAsFetchedFromICloud()
    async throws
  {
    let photos = GeneratedPhoto.distinct(4, idPrefix: "photo")
    let model = try model(of: [
      photos[0], photos[1].onlyInICloud(), photos[2], photos[3].onlyInICloud(),
    ])

    await model.scan()

    #expect(model.scanState == .complete)
    #expect(model.photosAnalyzed == 4)
    #expect(model.photosFetchedFromICloud == 2)
  }

  @MainActor @Test func aScanAsksForAThumbnailWithNetworkAccessOnlyWhereTheIPhoneHoldsNone()
    async throws
  {
    let photos = GeneratedPhoto.distinct(4, idPrefix: "photo")
    let (model, library) = try modelAndLibrary(of: [
      photos[0], photos[1].onlyInICloud(), photos[2], photos[3].unavailable(),
    ])

    await model.scan()

    #expect(library.thumbnailRequestsWithNetworkAccess.count == 2)
    #expect(Set(library.thumbnailRequestsWithNetworkAccess) == ["photo-2", "photo-4"])
  }

  @MainActor @Test func aScanOfAPhotoOnlyInICloudAsksTheIPhoneFirst() async throws {
    let (model, library) = try modelAndLibrary(of: [
      GeneratedPhoto.distinct(1, idPrefix: "photo")[0].onlyInICloud()
    ])

    await model.scan()

    #expect(library.thumbnailRequests == ["photo-1", "photo-1"])
    #expect(library.thumbnailRequestsWithNetworkAccess == ["photo-1"])
  }

  @MainActor @Test func aScanOfALibraryOnTheIPhoneFetchesNothingFromICloud() async throws {
    let (model, library) = try modelAndLibrary(of: GeneratedPhoto.distinct(4, idPrefix: "photo"))

    await model.scan()

    #expect(model.photosFetchedFromICloud == 0)
    #expect(library.thumbnailRequestsWithNetworkAccess == [])
  }

  @MainActor @Test func aSecondScanCountsOnlyWhatItFetchedFromICloudItself() async throws {
    let photos = GeneratedPhoto.distinct(4, idPrefix: "photo").map { $0.onlyInICloud() }
    let model = try model(of: photos)
    await model.scan()
    #expect(model.photosFetchedFromICloud == 4)

    await model.scan()

    #expect(model.photosFetchedFromICloud == 0)
    #expect(model.photosAnalyzed == 4)
  }

  /// A Scan of six Photos only in iCloud, stopped as the given stop does
  /// once it has analyzed two and fetched the thumbnails of all six: the
  /// model, and its analyzer, which lets every later analysis through.
  @MainActor
  private func scanOfPhotosOnlyInICloudStoppedAfterFetchingAll(
    by stop: (LibraryModel) -> Void
  ) async throws -> (model: LibraryModel, analyzer: WatchedAnalyzer) {
    let photos = GeneratedPhoto.distinct(6, idPrefix: "photo").map { $0.onlyInICloud() }
    let (model, analyzer, scan) = try await scanCaught(after: 2, of: photos)
    // The analyzer holds back the other four, whose thumbnails came.
    try #require(await eventually { analyzer.calls == 6 })
    stop(model)
    await scan.value
    analyzer.letGo()
    return (model, analyzer)
  }

  @MainActor @Test(.waitLimit)
  func aScanResumedAfterAPauseCountsThePhotosThePausedOneFetchedFromICloudEachOnce()
    async throws
  {
    let (model, _) = try await scanOfPhotosOnlyInICloudStoppedAfterFetchingAll { $0.pause() }
    #expect(model.photosFetchedFromICloud == 6)

    // It fetches again the four whose analysis the pause cut short.
    await model.resume()

    #expect(model.scanState == .complete)
    #expect(model.photosAnalyzed == 6)
    #expect(model.photosFetchedFromICloud == 6)
  }

  @MainActor @Test(.waitLimit)
  func aScanStartedAfterACancelCountsOnlyWhatItFetchedFromICloudItself() async throws {
    let (model, _) = try await scanOfPhotosOnlyInICloudStoppedAfterFetchingAll { $0.cancel() }
    #expect(model.photosFetchedFromICloud == 6)

    await model.scan()

    #expect(model.scanState == .complete)
    #expect(model.photosFetchedFromICloud == 4)
  }

  @MainActor @Test
  func aPhotoOnlyInICloudThatTheAnalyzerCannotAnalyzeIsCountedAsFetchedAndAsNotAnalyzed()
    async throws
  {
    let photo = GeneratedPhoto.distinct(1, idPrefix: "photo")[0].unanalyzable().onlyInICloud()
    let model = try model(of: [photo])

    await model.scan()

    #expect(model.photosFetchedFromICloud == 1)
    #expect(model.photosNotAnalyzed == 1)
    #expect(model.photosAnalyzed == 0)
  }

#endif
