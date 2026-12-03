// The Library Model under test runs on the Stand-ins, which exist in debug
// builds only.
#if DEBUG
  import PhotoDupCleanerCore
  import Testing

  /// What the library hands out of a Photo's Original, with network access
  /// allowed and at the Photo's full size, its own tests show
  /// (`InMemoryPhotoLibraryTests`); the model hands it to the full-screen
  /// view.
  @MainActor @Test func theModelHandsTheFullScreenViewThePhotosOriginal() async throws {
    let generated = GeneratedPhoto.distinct(2, idPrefix: "photo", pixelSize: originalSize)
    let model = try model(of: generated)

    let original = try #require(await model.original(of: generated[1].photo))

    #expect(pixels(of: original) == pixels(of: generated[1].image.render(originalSize)))
  }

  @MainActor @Test func aPhotoWhoseOriginalDoesNotComeHasNoneForTheFullScreenView() async throws {
    let unavailable = GeneratedPhoto.distinct(1, idPrefix: "photo")[0].unavailable()
    let model = try model(of: [unavailable])

    #expect(await model.original(of: unavailable.photo) == nil)
  }

  /// The full-screen view is the only place that loads an Original (spec
  /// 0001, Further Notes): a Scan analyzes thumbnails, the Photo Groups at
  /// launch come from the stored Analyses, and the screens show thumbnails,
  /// and none of them asks the library for one. The Photos are on the
  /// iPhone, only in iCloud, and nowhere; the library is the same from the
  /// Scan on.
  @MainActor @Test func onlyTheFullScreenViewAsksForAnOriginal() async throws {
    let generated = GeneratedPhoto.distinct(3, idPrefix: "photo")
    let photos = [generated[0], generated[1].onlyInICloud(), generated[2].unavailable()]
    let store = try SwiftDataStore()
    let (scanning, library) = try modelAndLibrary(of: photos, store: store)
    await scanning.scan()
    // The app launched again, on the same library and store.
    let model = LibraryModel(library: library, analyzer: StandInAnalyzer(), store: store)

    await model.groupThePhotosFromTheStoredAnalyses()
    for photo in photos {
      _ = await model.thumbnail(of: photo.photo)
    }

    #expect(scanning.photosAnalyzed == 2)
    #expect(library.originalRequests == [])

    _ = await model.original(of: generated[1].photo)

    #expect(library.originalRequests == ["photo-2"])
  }
#endif
