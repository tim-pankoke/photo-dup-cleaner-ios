// The Library Model under test runs on the Stand-ins, which exist in debug
// builds only.
#if DEBUG
  import PhotoDupCleanerCore
  import Testing

  @MainActor @Test func theModelHandsOutAPhotosOriginalForTheFullScreenViewAtItsFullSize()
    async throws
  {
    let generated = GeneratedPhoto.distinct(2, idPrefix: "photo", pixelSize: originalSize)
    let model = try model(of: generated)

    let original = try #require(await model.original(of: generated[1].photo))

    #expect(PixelSize(width: original.width, height: original.height) == originalSize)
    #expect(pixels(of: original) == pixels(of: generated[1].image.render(originalSize)))
  }

  /// The model asks for the Original with network access allowed, so iOS
  /// fetches it from iCloud Photos where the iPhone lacks it (spec 0001, The
  /// screens).
  @MainActor @Test func theOriginalOfAPhotoOnlyInICloudComesForTheFullScreenView() async throws {
    let generated = GeneratedPhoto.distinct(1, idPrefix: "photo", pixelSize: originalSize)[0]
    let model = try model(of: [generated.onlyInICloud()])

    let original = try #require(await model.original(of: generated.photo))

    #expect(pixels(of: original) == pixels(of: generated.image.render(originalSize)))
  }

  @MainActor @Test func aPhotoWhoseOriginalDoesNotComeHasNoneForTheFullScreenView() async throws {
    let unavailable = GeneratedPhoto.distinct(1, idPrefix: "photo")[0].unavailable()
    let model = try model(of: [unavailable])

    #expect(await model.original(of: unavailable.photo) == nil)
  }

  /// The full-screen view is the only place that loads an Original (spec
  /// 0001, Further Notes): a Scan analyzes thumbnails, the Clusters at
  /// launch come from the stored Analyses, and the screens show thumbnails,
  /// and none of them asks for one. The Photos are on the iPhone, only in
  /// iCloud, and nowhere.
  @MainActor @Test func onlyTheFullScreenViewAsksForAnOriginal() async throws {
    let generated = GeneratedPhoto.distinct(3, idPrefix: "photo")
    let photos = [generated[0], generated[1].onlyInICloud(), generated[2].unavailable()]
    let store = try SwiftDataStore()
    let (scanning, _) = try modelAndLibrary(of: photos, store: store)
    await scanning.scan()
    let (model, library) = try modelAndLibrary(of: photos, store: store)

    await model.groupThePhotosFromTheStoredAnalyses()
    for photo in photos {
      _ = await model.thumbnail(of: photo.photo)
    }
    await model.scan()

    #expect(model.photosAnalyzed == 2)
    #expect(library.originalRequests == [])

    _ = await model.original(of: generated[1].photo)

    #expect(library.originalRequests == ["photo-2"])
  }
#endif
