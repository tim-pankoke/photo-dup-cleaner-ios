// The Readout exists in debug builds only, and so do its tests.
#if DEBUG
  import PhotoDupCleanerCore
  import Testing

  /// Of four Photos of 4032 × 3024: one on the iPhone, one only in iCloud
  /// Photos, one whose thumbnail and Original never come, and one hidden.
  @Test func theReadoutListsEachPhotoTheLibraryHandsOutWithItsThumbnailAndItsOriginal() async {
    let photos = GeneratedPhoto.distinct(4, idPrefix: "photo")
    let library = InMemoryPhotoLibrary([
      photos[0], photos[1].onlyInICloud(), photos[2].unavailable(), photos[3].hidden(),
    ])

    let entries = await Readout.read(library)

    #expect(entries.map(\.photo) == photos.prefix(3).map(\.photo))
    let fitted = PixelSize(width: 512, height: 384)
    #expect(
      entries.map { try? $0.thumbnail.get() } == [
        Readout.ThumbnailSize(size: fitted, fetchedFromICloud: false),
        Readout.ThumbnailSize(size: fitted, fetchedFromICloud: true), nil,
      ])
    let full = PixelSize(width: 4032, height: 3024)
    #expect(entries.map { try? $0.original.get() } == [full, full, nil])
  }

  @Test func theReadoutListsEachPhotosSizeWhereTheLibraryKnowsIt() async {
    let photos = GeneratedPhoto.distinct(2, idPrefix: "photo")
    let library = InMemoryPhotoLibrary([photos[0].sized(2_345_678), photos[1]])

    #expect(await Readout.read(library).map(\.size) == [2_345_678, nil])
  }

  @Test func theReadoutOfAnEmptyLibraryListsNothing() async {
    #expect(await Readout.read(InMemoryPhotoLibrary([])).isEmpty)
  }
#endif
