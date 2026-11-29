// The Stand-ins exist in debug builds only, and so do their tests.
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

  @Test func underLimitedAccessTheInMemoryLibraryHandsOutOnlyTheSelectedPhotos() async {
    let photos = GeneratedPhoto.distinct(5, idPrefix: "photo")
    let library = InMemoryPhotoLibrary(
      [photos[0], photos[1].selected(), photos[2], photos[3].selected(), photos[4]],
      access: .limited)

    #expect(await library.photos().map(\.id) == ["photo-2", "photo-4"])
  }

  @Test func underLimitedAccessTheInMemoryLibraryHandsOutNoHiddenPhotoThoughSelected() async {
    let library = InMemoryPhotoLibrary(
      GeneratedPhoto.distinct(2, idPrefix: "shown").map { $0.selected() }
        + GeneratedPhoto.distinct(1, idPrefix: "hidden").map { $0.selected().hidden() },
      access: .limited)

    #expect(await library.photos().map(\.id) == ["shown-1", "shown-2"])
  }

  @Test func underLimitedAccessWithNoPhotoSelectedTheInMemoryLibraryHandsOutNone() async {
    let library = InMemoryPhotoLibrary(
      GeneratedPhoto.distinct(3, idPrefix: "photo"), access: .limited)

    #expect(await library.photos() == [])
  }

  @Test func underFullAccessTheInMemoryLibraryHandsOutSelectedAndOtherPhotosAlike() async {
    let photos = GeneratedPhoto.distinct(3, idPrefix: "photo")
    let library = InMemoryPhotoLibrary([photos[0].selected(), photos[1], photos[2]])

    #expect(await library.photos().map(\.id) == ["photo-1", "photo-2", "photo-3"])
  }

  @Test func selectingOtherPhotosChangesWhichTheInMemoryLibraryHandsOutUnderLimitedAccess() async {
    let photos = GeneratedPhoto.distinct(3, idPrefix: "photo")
    let library = InMemoryPhotoLibrary(
      [photos[0].selected(), photos[1], photos[2]], access: .limited)
    #expect(library.selectedPhotoIDs == ["photo-1"])

    library.select(["photo-2", "photo-3"])

    #expect(library.selectedPhotoIDs == ["photo-2", "photo-3"])
    #expect(await library.photos().map(\.id) == ["photo-2", "photo-3"])
  }

  @Test func selectingNoPhotoLeavesTheInMemoryLibraryNoneToHandOutUnderLimitedAccess() async {
    let library = InMemoryPhotoLibrary(
      GeneratedPhoto.distinct(2, idPrefix: "photo").map { $0.selected() }, access: .limited)

    library.select([])

    #expect(library.selectedPhotoIDs.isEmpty)
    #expect(await library.photos() == [])
  }

  @Test func thePickerOfTheInMemoryLibraryOffersEveryPhotoButTheHiddenOnesInCreationOrder() {
    let photos = GeneratedPhoto.distinct(3, idPrefix: "photo")
    let library = InMemoryPhotoLibrary(
      [photos[2], photos[0].selected(), photos[1].hidden()], access: .limited)

    #expect(library.photosToPickFrom.map(\.id) == ["photo-1", "photo-3"])
  }

  @Test func thePickerOfAnEmptyInMemoryLibraryOffersNoPhoto() {
    #expect(InMemoryPhotoLibrary([], access: .limited).photosToPickFrom.isEmpty)
  }

  @Test func theInMemoryLibraryStartsWithFullAccessUnlessGivenAnother() {
    #expect(InMemoryPhotoLibrary([]).access == .full)
    #expect(InMemoryPhotoLibrary([], access: .restricted).access == .restricted)
  }

  @Test(arguments: [LibraryAccess.full, .limited, .denied])
  func anInMemoryLibraryNotYetAskedGrantsTheAccessGivenWhenAskedAndKeepsIt(
    answer: LibraryAccess
  ) async {
    let library = InMemoryPhotoLibrary([], access: .notYetAsked, whenAsked: answer)

    #expect(await library.requestFullAccess() == answer)
    #expect(library.access == answer)
    #expect(await library.requestFullAccess() == answer)
    #expect(library.fullAccessRequests == 2)
  }

  @MainActor @Test(.waitLimit, arguments: [LibraryAccess.full, .limited, .denied])
  func anInMemoryLibraryNotYetAskedWithoutAnAnswerGivenWaitsForTheUsersAnswer(
    answer: LibraryAccess
  ) async {
    let library = InMemoryPhotoLibrary([], access: .notYetAsked, whenAsked: nil)
    let request = Task { await library.requestFullAccess() }
    #expect(await eventually { library.fullAccessRequests == 1 })
    #expect(library.access == .notYetAsked)

    library.answer(answer)

    #expect(await request.value == answer)
    #expect(library.access == answer)
  }

  @Test func answeringAnInMemoryLibraryAskedBeforeChangesNothing() {
    let library = InMemoryPhotoLibrary([], access: .denied, whenAsked: nil)

    library.answer(.full)

    #expect(library.access == .denied)
  }

  @Test(arguments: [LibraryAccess.full, .limited, .denied, .restricted])
  func anInMemoryLibraryAskedBeforeKeepsItsAccessWhenAskedAgain(access: LibraryAccess) async {
    let library = InMemoryPhotoLibrary([], access: access, whenAsked: .full)

    #expect(await library.requestFullAccess() == access)
    #expect(library.access == access)
    #expect(library.fullAccessRequests == 1)
  }

  @Test func changingTheAccessOfTheInMemoryLibraryChangesWhatItHandsOut() async {
    let library = InMemoryPhotoLibrary(
      GeneratedPhoto.distinct(2, idPrefix: "photo"), access: .denied)

    library.changeAccess(to: .full)

    #expect(library.access == .full)
    #expect(await library.photos().map(\.id) == ["photo-1", "photo-2"])
  }

  @Test(arguments: [LibraryAccess.denied, .limited, .full])
  func onTheAppsPageInSettingsTheUserChoosesBetweenNoLimitedAndFullAccess(access: LibraryAccess) {
    let library = InMemoryPhotoLibrary([], access: access)

    #expect(library.accessesToChooseInSettings == [.denied, .limited, .full])
  }

  @Test(arguments: [LibraryAccess.notYetAsked, .restricted])
  func onTheAppsPageInSettingsTheUserChoosesNoAccessBeforeTheAppAskedOrUnderRestrictions(
    access: LibraryAccess
  ) {
    let library = InMemoryPhotoLibrary([], access: access)

    #expect(library.accessesToChooseInSettings.isEmpty)
  }

  @Test(arguments: [LibraryAccess.notYetAsked, .denied, .restricted])
  func withoutAccessTheInMemoryLibraryHandsOutNoPhoto(access: LibraryAccess) async {
    let library = InMemoryPhotoLibrary(
      GeneratedPhoto.distinct(3, idPrefix: "photo").map { $0.selected() }, access: access)

    #expect(await library.photos() == [])
  }

  /// The sizes on each side of 512 are `PixelSize.thumbnailSize`'s tests.
  @Test func theInMemoryLibraryHandsOutAThumbnailOfThePhotosThumbnailSize() async throws {
    let generated = GeneratedPhoto.distinct(
      1, idPrefix: "photo", pixelSize: PixelSize(width: 3024, height: 4032))
    let library = InMemoryPhotoLibrary(generated)

    let thumbnail = try await library.thumbnail(of: generated[0].photo)

    #expect(
      PixelSize(width: thumbnail.width, height: thumbnail.height)
        == PixelSize(width: 384, height: 512))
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

  /// A stopped Scan cancels the thumbnails it asked for, and saves once one
  /// of them has ended.
  @Test func aPacedThumbnailWhoseTaskIsCancelledEndsWithoutTakingItsPace() async {
    let generated = GeneratedPhoto.distinct(1, idPrefix: "photo")
    let library = InMemoryPhotoLibrary(generated, pace: .seconds(60))
    let request = Task { try await library.thumbnail(of: generated[0].photo) }

    request.cancel()

    await #expect(throws: CancellationError.self) { try await request.value }
  }

  @Test func aPhotoTheInMemoryLibraryDoesNotHoldHasNoThumbnail() async {
    let library = InMemoryPhotoLibrary(GeneratedPhoto.distinct(1, idPrefix: "held"))
    let stranger = GeneratedPhoto.distinct(1, idPrefix: "stranger")[0].photo

    await #expect(throws: InMemoryPhotoLibrary.Error.noSuchPhoto("stranger-1")) {
      try await library.thumbnail(of: stranger)
    }
  }
#endif
