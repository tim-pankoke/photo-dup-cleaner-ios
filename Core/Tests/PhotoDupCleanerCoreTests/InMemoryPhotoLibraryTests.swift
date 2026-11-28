// The stand-ins exist in debug builds only, and so do their tests.
#if DEBUG
  import Foundation
  import PhotoDupCleanerCore
  import Testing

  @Test func theInMemoryLibraryHandsOutItsPhotosInCreationOrderWithTheirDatesAndStatuses() async {
    let noon = Date(timeIntervalSince1970: 1_780_000_000)
    let later = Photo(
      id: "later", creationDate: noon + 60, modificationDate: noon + 3_600,
      pixelSize: PixelSize(width: 3024, height: 4032), isFavorite: true, isEdited: true)
    let earlier = Photo(
      id: "earlier", creationDate: noon, modificationDate: noon,
      pixelSize: PixelSize(width: 1170, height: 2532), isScreenshot: true)
    let library = InMemoryPhotoLibrary([
      GeneratedPhoto(later, image: GeneratedImage(seed: 1)),
      GeneratedPhoto(earlier, image: GeneratedImage(seed: 2)),
    ])

    #expect(await library.photos() == [earlier, later])
  }

  @Test func theInMemoryLibraryHandsOutNoHiddenPhoto() async {
    let library = InMemoryPhotoLibrary(
      GeneratedPhoto.distinct(3, idPrefix: "shown")
        + GeneratedPhoto.distinct(2, idPrefix: "hidden").map { $0.hidden() })

    #expect(await library.photos().map(\.id) == ["shown-1", "shown-2", "shown-3"])
  }

  @Test func anEmptyInMemoryLibraryHandsOutNoPhoto() async {
    #expect(await InMemoryPhotoLibrary([]).photos() == [])
  }

  @Test(
    "A thumbnail fits into 512 × 512 and keeps the Photo's aspect",
    arguments: [
      (PixelSize(width: 4032, height: 3024), PixelSize(width: 512, height: 384)),
      (PixelSize(width: 3024, height: 4032), PixelSize(width: 384, height: 512)),
      (PixelSize(width: 513, height: 513), PixelSize(width: 512, height: 512)),
      (PixelSize(width: 512, height: 512), PixelSize(width: 512, height: 512)),
      (PixelSize(width: 511, height: 300), PixelSize(width: 511, height: 300)),
    ])
  func aThumbnailFitsInto512By512(photoSize: PixelSize, thumbnailSize: PixelSize) async throws {
    let generated = GeneratedPhoto.distinct(1, idPrefix: "photo", pixelSize: photoSize)
    let library = InMemoryPhotoLibrary(generated)

    let thumbnail = try await library.thumbnail(of: generated[0].photo)

    #expect(PixelSize(width: thumbnail.width, height: thumbnail.height) == thumbnailSize)
  }

  @Test func aThumbnailShowsItsPhotosOwnImage() async throws {
    let generated = GeneratedPhoto.distinct(2, idPrefix: "photo")
    let library = InMemoryPhotoLibrary(generated)

    let first = try await library.thumbnail(of: generated[0].photo)
    let second = try await library.thumbnail(of: generated[1].photo)
    let firstAgain = try await library.thumbnail(of: generated[0].photo)

    #expect(pixels(of: first) == pixels(of: firstAgain))
    #expect(pixels(of: first) != pixels(of: second))
  }

  @Test func theInMemoryLibraryRecordsWhichThumbnailsWereAskedFor() async throws {
    let generated = GeneratedPhoto.distinct(3, idPrefix: "photo")
    let library = InMemoryPhotoLibrary(generated)

    _ = try await library.thumbnail(of: generated[2].photo)
    _ = try await library.thumbnail(of: generated[0].photo)

    #expect(library.thumbnailRequests == ["photo-3", "photo-1"])
  }

  @Test func aPacedLibraryTakesItsPaceForEachThumbnail() async throws {
    let generated = GeneratedPhoto.distinct(1, idPrefix: "photo")
    let library = InMemoryPhotoLibrary(generated, pace: .milliseconds(200))

    let took = try await ContinuousClock().measure {
      _ = try await library.thumbnail(of: generated[0].photo)
    }

    #expect(took >= .milliseconds(200))
  }

  @Test func aPhotoTheInMemoryLibraryDoesNotHoldHasNoThumbnail() async {
    let library = InMemoryPhotoLibrary(GeneratedPhoto.distinct(1, idPrefix: "held"))
    let stranger = GeneratedPhoto.distinct(1, idPrefix: "stranger")[0].photo

    await #expect(throws: InMemoryPhotoLibrary.Error.noSuchPhoto("stranger-1")) {
      try await library.thumbnail(of: stranger)
    }
  }
#endif
