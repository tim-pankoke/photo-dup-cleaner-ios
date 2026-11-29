// The Library Model under test runs on the Stand-ins, which exist in debug
// builds only.
#if DEBUG
  import Foundation
  import PhotoDupCleanerCore
  import Testing

  /// A Library Model of a library that changes between Scans, its analyzer,
  /// watched, and its store, after a first Scan of the Photos given.
  @MainActor
  private func scanned(_ photos: [GeneratedPhoto]) async throws -> (
    model: LibraryModel, library: InMemoryPhotoLibrary, analyzer: WatchedAnalyzer,
    store: SwiftDataStore
  ) {
    let library = InMemoryPhotoLibrary(photos)
    let analyzer = WatchedAnalyzer()
    let store = try SwiftDataStore()
    let model = LibraryModel(library: library, analyzer: analyzer, store: store)
    await model.scan()
    return (model, library, analyzer, store)
  }

  @MainActor @Test func aScanAnalyzesThePhotosAddedSinceTheLastScanAndOnlyThose() async throws {
    let photos = GeneratedPhoto.distinct(6, idPrefix: "photo")
    let (model, library, analyzer, store) = try await scanned(Array(photos.prefix(4)))

    library.change(to: photos)
    await model.scan()

    #expect(analyzer.calls == 6)
    #expect(Set(library.thumbnailRequests.dropFirst(4)) == ["photo-5", "photo-6"])
    #expect(model.photosInLibrary == 6)
    #expect(model.photosAnalyzed == 6)
    #expect(try await store.analyses().count == 6)
  }

  @MainActor
  @Test(
    "A Scan analyzes again a Photo whose modification date differs from its Analysis's",
    arguments: [1, -1, 86_400] as [TimeInterval])
  func aScanAnalyzesAgainAPhotoWhoseModificationDateDiffers(by seconds: TimeInterval)
    async throws
  {
    let photos = GeneratedPhoto.distinct(4, idPrefix: "photo")
    let (model, library, analyzer, store) = try await scanned(photos)
    let edited = photos[2].edited(after: seconds)

    library.change(to: [photos[0], photos[1], edited, photos[3]])
    await model.scan()

    #expect(analyzer.calls == 5)
    #expect(library.thumbnailRequests.dropFirst(4) == ["photo-3"])
    #expect(model.photosAnalyzed == 4)
    let analysis = try #require(try await store.analyses().first { $0.photoID == "photo-3" })
    #expect(analysis.photoModificationDate == edited.photo.modificationDate)
    #expect(try await store.analyses().count == 4)
  }

  @MainActor @Test(.waitLimit)
  func aPhotoEditedSinceItsAnalysisCountsAsAnalyzedOnlyOnceItIsAnalyzedAgain() async throws {
    let photos = GeneratedPhoto.distinct(4, idPrefix: "photo")
    let store = try SwiftDataStore()
    await LibraryModel(
      library: InMemoryPhotoLibrary(photos), analyzer: StandInAnalyzer(), store: store
    ).scan()

    let (model, analyzer, scan) = try await scanCaught(
      after: 0, of: [photos[0], photos[1].edited(), photos[2], photos[3]], store: store)

    #expect(await eventually { model.photosInLibrary == 4 })
    #expect(model.photosAnalyzed == 3)
    #expect(model.progress == 0.75)
    analyzer.letGo()
    await scan.value
    #expect(model.photosAnalyzed == 4)
  }

  @MainActor @Test func aScanDeletesTheAnalysesOfThePhotosThatAreGone() async throws {
    let photos = GeneratedPhoto.distinct(4, idPrefix: "photo")
    let (model, library, analyzer, store) = try await scanned(photos)

    library.change(to: [photos[0], photos[2]])
    await model.scan()

    #expect(try await store.analyses().map(\.photoID) == ["photo-1", "photo-3"])
    #expect(analyzer.calls == 4)
    #expect(model.photosInLibrary == 2)
    #expect(model.photosAnalyzed == 2)
  }

  @MainActor @Test func aScanOfALibraryEmptiedSinceDeletesEveryAnalysis() async throws {
    let (model, library, _, store) = try await scanned(
      GeneratedPhoto.distinct(4, idPrefix: "photo"))

    library.change(to: [])
    await model.scan()

    #expect(try await store.analyses() == [])
    #expect(model.scanState == .complete)
    #expect(model.photosInLibrary == 0)
    #expect(model.photosAnalyzed == 0)
  }

  @MainActor @Test func aScanThatFindsNoPhotoGoneDeletesNoAnalysis() async throws {
    let photos = GeneratedPhoto.distinct(4, idPrefix: "photo")
    let (model, library, _, store) = try await scanned(photos)

    library.change(to: photos + GeneratedPhoto.distinct(1, idPrefix: "added", firstSeed: 11))
    await model.scan()

    #expect(
      try await store.analyses().map(\.photoID) == [
        "added-1", "photo-1", "photo-2", "photo-3", "photo-4",
      ])
  }

  @MainActor @Test
  func aPhotoEditedSinceItsAnalysisThatFailsKeepsNoAnalysisOfHowItLookedBefore() async throws {
    let photos = GeneratedPhoto.distinct(3, idPrefix: "photo")
    let (model, library, _, store) = try await scanned(photos)

    library.change(to: [photos[0], photos[1].edited().unavailable(), photos[2]])
    await model.scan()

    #expect(model.photosAnalyzed == 2)
    #expect(model.photosNotAnalyzed == 1)
    #expect(try await store.analyses().map(\.photoID) == ["photo-1", "photo-3"])
  }

  @MainActor @Test func aModelOfAnotherAnalysisVersionAnalyzesEveryPhotoAgain() async throws {
    let store = try SwiftDataStore()
    let library = InMemoryPhotoLibrary(GeneratedPhoto.distinct(6, idPrefix: "photo"))
    await LibraryModel(library: library, analyzer: StandInAnalyzer(), store: store).scan()
    let analyzer = WatchedAnalyzer()
    let raised = LibraryModel(
      library: library, analyzer: analyzer, store: store,
      analysisVersion: Analysis.currentVersion + 1)

    await raised.scan()

    #expect(analyzer.calls == 6)
    #expect(raised.photosAnalyzed == 6)
    #expect(
      try await store.analyses().map(\.version)
        == Array(repeating: Analysis.currentVersion + 1, count: 6))
  }

  @MainActor @Test func aModelOfTheSameAnalysisVersionAnalyzesNoPhotoAgain() async throws {
    let store = try SwiftDataStore()
    let library = InMemoryPhotoLibrary(GeneratedPhoto.distinct(6, idPrefix: "photo"))
    await LibraryModel(
      library: library, analyzer: StandInAnalyzer(), store: store, analysisVersion: 2
    ).scan()
    let analyzer = WatchedAnalyzer()

    await LibraryModel(library: library, analyzer: analyzer, store: store, analysisVersion: 2)
      .scan()

    #expect(analyzer.calls == 0)
  }

  @MainActor @Test func aModelAnalyzesWithTheCurrentAnalysisVersionByDefault() async throws {
    let store = try SwiftDataStore()

    await LibraryModel(
      library: InMemoryPhotoLibrary(GeneratedPhoto.distinct(1, idPrefix: "photo")),
      analyzer: StandInAnalyzer(), store: store
    ).scan()

    #expect(try await store.analyses().map(\.version) == [Analysis.currentVersion])
  }

  @MainActor @Test
  func favoriteAndScreenshotStatusComeFromTheLibraryAtEveryScanWithoutANewAnalysis() async throws {
    let photos = GeneratedPhoto.distinct(3, idPrefix: "photo")
    let (model, library, analyzer, _) = try await scanned(photos)
    #expect(model.photos.map(\.isFavorite) == [false, false, false])

    // A favorite or a screenshot status leaves the modification date as it is.
    library.change(to: [
      photos[0].changed(isFavorite: true), photos[1], photos[2].changed(isScreenshot: true),
    ])
    await model.scan()

    #expect(analyzer.calls == 3)
    #expect(model.photos.map(\.isFavorite) == [true, false, false])
    #expect(model.photos.map(\.isScreenshot) == [false, false, true])
  }

  @MainActor @Test func editedStatusAndPixelSizeComeFromTheLibraryAtEveryScan() async throws {
    let photos = GeneratedPhoto.distinct(2, idPrefix: "photo")
    let (model, library, _, _) = try await scanned(photos)
    let cropped = PixelSize(width: 3000, height: 2000)

    library.change(to: [photos[0], photos[1].edited().changed(pixelSize: cropped)])
    await model.scan()

    #expect(model.photos.map(\.isEdited) == [false, true])
    #expect(model.photos.map(\.pixelSize) == [PixelSize(width: 4032, height: 3024), cropped])
  }

  @MainActor @Test func aScanHandsOutThePhotosOfTheLibraryInCreationOrder() async throws {
    let photos = GeneratedPhoto.distinct(3, idPrefix: "photo")

    let (model, _, _, _) = try await scanned([photos[2], photos[0], photos[1]])

    #expect(model.photos == photos.map(\.photo))
  }

  @MainActor @Test func beforeTheFirstScanTheModelHoldsNoPhoto() throws {
    #expect(try model(of: GeneratedPhoto.distinct(3, idPrefix: "photo")).photos == [])
  }

  @MainActor @Test func aScanOfAnEmptyLibraryHoldsNoPhoto() async throws {
    let (model, _, _, _) = try await scanned([])

    #expect(model.photos == [])
  }
#endif
