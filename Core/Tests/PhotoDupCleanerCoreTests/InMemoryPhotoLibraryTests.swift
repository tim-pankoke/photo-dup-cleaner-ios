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

  /// The pixels of the thumbnail the Photo's image gives at 512 × 384, the
  /// thumbnail size of a Photo of 4032 × 3024.
  private func thumbnailPixels(of generated: GeneratedPhoto) -> [UInt8] {
    pixels(of: generated.image.render(PixelSize(width: 512, height: 384)))
  }

  /// The sizes on each side of 512 are `PixelSize.thumbnailSize`'s tests.
  @Test func theInMemoryLibraryHandsOutAThumbnailOfThePhotosThumbnailSize() async throws {
    let generated = GeneratedPhoto.distinct(
      1, idPrefix: "photo", pixelSize: PixelSize(width: 3024, height: 4032))
    let library = InMemoryPhotoLibrary(generated)

    let thumbnail = try await library.thumbnail(of: generated[0].photo).image

    #expect(PixelSize(of: thumbnail) == PixelSize(width: 384, height: 512))
  }

  @Test func aThumbnailShowsItsPhotosOwnImage() async throws {
    let generated = GeneratedPhoto.distinct(2, idPrefix: "photo")
    let library = InMemoryPhotoLibrary(generated)

    let first = try await library.thumbnail(of: generated[0].photo).image
    let second = try await library.thumbnail(of: generated[1].photo).image
    let firstAgain = try await library.thumbnail(of: generated[0].photo).image

    #expect(pixels(of: first) == pixels(of: firstAgain))
    #expect(pixels(of: first) != pixels(of: second))
  }

  @Test func theInMemoryLibraryRecordsWhichThumbnailsWereAskedFor() async throws {
    let generated = GeneratedPhoto.distinct(3, idPrefix: "photo")
    let library = InMemoryPhotoLibrary([generated[0], generated[1], generated[2].onlyInICloud()])

    _ = try await library.thumbnail(of: generated[2].photo)
    _ = try await library.thumbnail(of: generated[0].photo)

    // Once each, though the first came only once asked again.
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

  /// The failing-and-icloud Fixture's Photos that are not on the iPhone take
  /// twice as long as the others, as a Scan of it in the app shows.
  @Test(arguments: [GeneratedPhoto.Availability.onlyInICloud, .unavailable])
  func aPacedLibraryTakesItsPaceAgainWhereItAsksAgainWithNetworkAccess(
    availability: GeneratedPhoto.Availability
  ) async {
    let generated = GeneratedPhoto.distinct(1, idPrefix: "photo")[0]
    let library = InMemoryPhotoLibrary(
      [GeneratedPhoto(generated.photo, image: generated.image, availability: availability)],
      pace: .milliseconds(200))

    let took = await ContinuousClock().measure {
      _ = try? await library.thumbnail(of: generated.photo)
    }

    #expect(took >= .milliseconds(400))
  }

  /// A stopped Scan cancels the thumbnails it asked for, and saves once one
  /// of them has ended.
  @Test func aPacedThumbnailWhoseTaskIsCancelledEndsWithoutTakingItsPace() async {
    let generated = GeneratedPhoto.distinct(1, idPrefix: "photo")
    let library = InMemoryPhotoLibrary(generated, pace: .seconds(60))
    let request = Task {
      try await library.thumbnail(of: generated[0].photo)
    }

    request.cancel()

    await #expect(throws: CancellationError.self) { try await request.value }
  }

  @Test func aCancelledThumbnailOfAPhotoOnlyInICloudIsNotAskedForAgainWithNetworkAccess() async {
    let generated = GeneratedPhoto.distinct(1, idPrefix: "photo")[0].onlyInICloud()
    let library = InMemoryPhotoLibrary([generated], pace: .seconds(60))
    let request = Task {
      try await library.thumbnail(of: generated.photo)
    }

    request.cancel()

    await #expect(throws: CancellationError.self) { try await request.value }
    #expect(library.thumbnailRequestsWithNetworkAccess == [])
  }

  @Test func theThumbnailOfAPhotoOnTheIPhoneComesWithoutNetworkAccessAndSaysSo() async throws {
    let generated = GeneratedPhoto.distinct(1, idPrefix: "photo")
    let library = InMemoryPhotoLibrary(generated)

    let thumbnail = try await library.thumbnail(of: generated[0].photo)

    #expect(pixels(of: thumbnail.image) == thumbnailPixels(of: generated[0]))
    #expect(!thumbnail.fetchedFromICloud)
    #expect(library.thumbnailRequestsWithNetworkAccess == [])
  }

  @Test
  func theThumbnailOfAPhotoOnlyInICloudComesOnceTheLibraryAsksAgainWithNetworkAccessAndSaysSo()
    async throws
  {
    let generated = GeneratedPhoto.distinct(1, idPrefix: "photo")[0].onlyInICloud()
    let library = InMemoryPhotoLibrary([generated])

    let thumbnail = try await library.thumbnail(of: generated.photo)

    #expect(pixels(of: thumbnail.image) == thumbnailPixels(of: generated))
    #expect(thumbnail.fetchedFromICloud)
    #expect(library.thumbnailRequestsWithNetworkAccess == ["photo-1"])
  }

  @Test func theThumbnailOfAnUnavailablePhotoNeverComesEvenWithNetworkAccess() async {
    let generated = GeneratedPhoto.distinct(1, idPrefix: "photo")[0].unavailable()
    let library = InMemoryPhotoLibrary([generated])

    await #expect(throws: InMemoryPhotoLibrary.Error.unavailable("photo-1")) {
      try await library.thumbnail(of: generated.photo)
    }
    #expect(library.thumbnailRequestsWithNetworkAccess == ["photo-1"])
  }

  @Test func anUnanalyzablePhotosThumbnailComesButTheStandInAnalyzerCannotAnalyzeIt() async throws {
    let generated = GeneratedPhoto.distinct(1, idPrefix: "photo")[0].unanalyzable()
    let library = InMemoryPhotoLibrary([generated])

    let thumbnail = try await library.thumbnail(of: generated.photo)

    await #expect(throws: StandInAnalyzer.Error.noContrast) {
      try await StandInAnalyzer().analyze(thumbnail.image)
    }
  }

  @Test func theInMemoryLibraryHandsOutAPhotoOnlyInICloudOrUnavailableAsAnyOther() async {
    let generated = GeneratedPhoto.distinct(3, idPrefix: "photo")
    let library = InMemoryPhotoLibrary([
      generated[0], generated[1].onlyInICloud(), generated[2].unavailable(),
    ])

    #expect(await library.photos() == generated.map(\.photo))
  }

  @Test func theInMemoryLibraryAsksAgainWithNetworkAccessOnlyWhereTheIPhoneHoldsNoThumbnail()
    async throws
  {
    let generated = GeneratedPhoto.distinct(4, idPrefix: "photo")
    let library = InMemoryPhotoLibrary([
      generated[0], generated[1].onlyInICloud(), generated[2], generated[3].unavailable(),
    ])

    for photo in generated.reversed() {
      _ = try? await library.thumbnail(of: photo.photo)
    }

    #expect(library.thumbnailRequests == ["photo-4", "photo-3", "photo-2", "photo-1"])
    #expect(library.thumbnailRequestsWithNetworkAccess == ["photo-4", "photo-2"])
  }

  @Test func aLibraryThatAskedForNoThumbnailRecordsNone() {
    let library = InMemoryPhotoLibrary(GeneratedPhoto.distinct(3, idPrefix: "photo"))

    #expect(library.thumbnailRequests == [])
    #expect(library.thumbnailRequestsWithNetworkAccess == [])
  }

  @Test func aChangedLibraryHandsOutItsNewPhotosAndTheirThumbnails() async throws {
    let before = GeneratedPhoto.distinct(3, idPrefix: "photo")
    let after = GeneratedPhoto.distinct(2, idPrefix: "photo", firstSeed: 11)
    let library = InMemoryPhotoLibrary(before)

    library.change(to: after)

    #expect(await library.photos() == after.map(\.photo))
    let thumbnail = try await library.thumbnail(of: after[0].photo).image
    #expect(pixels(of: thumbnail) == thumbnailPixels(of: after[0]))
  }

  @Test func underLimitedAccessAChangedLibraryHandsOutTheSelectedPhotosItStillHolds() async {
    let photos = GeneratedPhoto.distinct(3, idPrefix: "photo")
    let library = InMemoryPhotoLibrary(
      [photos[0].selected(), photos[1].selected(), photos[2]], access: .limited)

    library.change(to: [photos[1], photos[2]])

    #expect(library.selectedPhotoIDs == ["photo-1", "photo-2"])
    #expect(await library.photos().map(\.id) == ["photo-2"])
  }

  @Test func aLibraryChangedToNoPhotoHandsOutNone() async {
    let library = InMemoryPhotoLibrary(GeneratedPhoto.distinct(3, idPrefix: "photo"))

    library.change(to: [])

    #expect(await library.photos() == [])
  }

  @Test func aPhotoTheInMemoryLibraryDoesNotHoldHasNoThumbnail() async {
    let library = InMemoryPhotoLibrary(GeneratedPhoto.distinct(1, idPrefix: "held"))
    let stranger = GeneratedPhoto.distinct(1, idPrefix: "stranger")[0].photo

    await #expect(throws: InMemoryPhotoLibrary.Error.noSuchPhoto("stranger-1")) {
      try await library.thumbnail(of: stranger)
    }
  }

  /// The Photos are given latest first, and the one held is asked for first,
  /// so that only counting in creation order hands out these two.
  @Test(.waitLimit)
  func aLibraryHoldingAfterTwoHandsOutTheThumbnailsOfItsFirstTwoPhotosInCreationOrder()
    async throws
  {
    let generated = GeneratedPhoto.distinct(3, idPrefix: "photo")
    let library = InMemoryPhotoLibrary(generated.reversed(), holdingAfter: 2)
    let third = Task { try await library.thumbnail(of: generated[2].photo) }

    let second = try await library.thumbnail(of: generated[1].photo)
    let first = try await library.thumbnail(of: generated[0].photo)

    #expect(pixels(of: first.image) == thumbnailPixels(of: generated[0]))
    #expect(pixels(of: second.image) == thumbnailPixels(of: generated[1]))
    third.cancel()
    await #expect(throws: CancellationError.self) { try await third.value }
  }

  /// The first Photo is not selected, so that only counting the Photos the
  /// Access lets it hand out hands out the second's thumbnail.
  @Test(.waitLimit)
  func underLimitedAccessALibraryHoldingAfterOneHandsOutTheThumbnailOfTheFirstSelectedPhoto()
    async throws
  {
    let generated = GeneratedPhoto.distinct(3, idPrefix: "photo")
    let library = InMemoryPhotoLibrary(
      [generated[0], generated[1].selected(), generated[2].selected()], access: .limited,
      holdingAfter: 1)
    let third = Task { try await library.thumbnail(of: generated[2].photo) }

    let second = try await library.thumbnail(of: generated[1].photo)

    #expect(pixels(of: second.image) == thumbnailPixels(of: generated[1]))
    third.cancel()
    await #expect(throws: CancellationError.self) { try await third.value }
  }

  /// Unpaced, a thumbnail the library does not hold comes long before the
  /// test cancels its request.
  @Test(.waitLimit, arguments: [0, 2])
  func aHoldingLibraryHoldsTheThumbnailOfEveryLaterPhotoUntilItsTaskIsCancelled(
    holdingAfter held: Int
  ) async throws {
    let generated = GeneratedPhoto.distinct(4, idPrefix: "photo")
    let library = InMemoryPhotoLibrary(generated, holdingAfter: held)
    let next = Task { try await library.thumbnail(of: generated[held].photo) }
    let last = Task { try await library.thumbnail(of: generated[3].photo) }

    #expect(await eventually { library.thumbnailRequests.count == 2 })
    try await Task.sleep(for: .milliseconds(50))
    next.cancel()
    last.cancel()

    await #expect(throws: CancellationError.self) { try await next.value }
    await #expect(throws: CancellationError.self) { try await last.value }
  }

  /// So that the Scans after the one held, which a stop cancelled, run.
  @Test(.waitLimit)
  func onceARequestItHeldIsCancelledAHoldingLibraryHoldsNoMore() async throws {
    let generated = GeneratedPhoto.distinct(3, idPrefix: "photo")
    let library = InMemoryPhotoLibrary(generated, holdingAfter: 1)
    let held = Task { try await library.thumbnail(of: generated[1].photo) }
    #expect(await eventually { library.thumbnailRequests == ["photo-2"] })
    held.cancel()
    await #expect(throws: CancellationError.self) { try await held.value }

    let second = try await library.thumbnail(of: generated[1].photo)
    let third = try await library.thumbnail(of: generated[2].photo)

    #expect(pixels(of: second.image) == thumbnailPixels(of: generated[1]))
    #expect(pixels(of: third.image) == thumbnailPixels(of: generated[2]))
  }

  /// So that a Scan that goes on in the background, which nothing cancels,
  /// runs once the app left the foreground.
  @Test(.waitLimit)
  func onceTheAppLeftTheForegroundAHoldingLibraryHandsOutWhatItHeldAndHoldsNoMore() async throws {
    let generated = GeneratedPhoto.distinct(3, idPrefix: "photo")
    let library = InMemoryPhotoLibrary(generated, holdingAfter: 1)
    let held = Task { try await library.thumbnail(of: generated[1].photo) }
    #expect(await eventually { library.thumbnailRequests == ["photo-2"] })

    library.appLeftTheForeground()

    let second = try await held.value
    let third = try await library.thumbnail(of: generated[2].photo)
    #expect(pixels(of: second.image) == thumbnailPixels(of: generated[1]))
    #expect(pixels(of: third.image) == thumbnailPixels(of: generated[2]))
  }

  /// So that a UI test can leave the app after a Scan that held nothing, and
  /// see the Check on the return held. Unpaced, a thumbnail the library does
  /// not hold comes long before the test cancels its request.
  @Test(.waitLimit)
  func aHoldingLibraryThatHeldNothingBackYetKeepsItsHoldAsTheAppLeavesTheForeground()
    async throws
  {
    let generated = GeneratedPhoto.distinct(3, idPrefix: "photo")
    let library = InMemoryPhotoLibrary(generated, holdingAfter: 1)
    _ = try await library.thumbnail(of: generated[0].photo)

    library.appLeftTheForeground()

    let held = Task { try await library.thumbnail(of: generated[1].photo) }
    #expect(await eventually { library.thumbnailRequests.count == 2 })
    try await Task.sleep(for: .milliseconds(50))
    held.cancel()
    await #expect(throws: CancellationError.self) { try await held.value }
  }

  /// As a UI test holds a Scan, to see it run and stop it however slow the
  /// runner.
  @MainActor @Test(.waitLimit)
  func aScanOfAHoldingLibraryStaysRunningOnceItIsDoneWithThatManyPhotosUntilItIsCancelled()
    async throws
  {
    let store = try SwiftDataStore()
    let (model, _) = try modelAndLibrary(
      of: GeneratedPhoto.distinct(12, idPrefix: "photo"), holdingAfter: 5, store: store)
    let scan = Task { await model.scan() }

    #expect(await eventually { model.photosDone == 5 })
    // Unpaced, a Scan that is not held is done with the rest long before.
    try await Task.sleep(for: .milliseconds(50))
    #expect(model.photosDone == 5)
    #expect(model.scanState == .running)
    model.cancel()
    await scan.value

    #expect(model.scanState == .cancelled)
    #expect(model.photosAnalyzed == 5)
    #expect(try await store.analyses().count == 5)
    await model.scan()
    #expect(model.scanState == .complete)
    #expect(model.photosAnalyzed == 12)
  }

  @MainActor @Test(.waitLimit) func aScanOfAnEmptyHoldingLibraryCompletes() async throws {
    let model = try modelAndLibrary(of: [], holdingAfter: 0).model

    await model.scan()

    #expect(model.scanState == .complete)
    #expect(model.photosInLibrary == 0)
  }

  @Test func theOriginalOfAPhotoShowsItsOwnImageAtThePhotosFullSize() async throws {
    let generated = GeneratedPhoto.distinct(2, idPrefix: "photo", pixelSize: originalSize)
    let library = InMemoryPhotoLibrary(generated)

    let original = try await library.original(of: generated[1].photo)

    #expect(PixelSize(of: original) == originalSize)
    #expect(pixels(of: original) == pixels(of: generated[1].image.render(originalSize)))
  }

  /// The Original comes with network access allowed, so iOS fetches it from
  /// iCloud Photos where the iPhone lacks it.
  @Test func theOriginalOfAPhotoOnlyInICloudComes() async throws {
    let generated = GeneratedPhoto.distinct(1, idPrefix: "photo", pixelSize: originalSize)[0]
    let library = InMemoryPhotoLibrary([generated.onlyInICloud()])

    let original = try await library.original(of: generated.photo)

    #expect(pixels(of: original) == pixels(of: generated.image.render(originalSize)))
  }

  @Test func theOriginalOfAnUnavailablePhotoNeverComes() async {
    let generated = GeneratedPhoto.distinct(1, idPrefix: "photo")[0].unavailable()
    let library = InMemoryPhotoLibrary([generated])

    await #expect(throws: InMemoryPhotoLibrary.Error.unavailable("photo-1")) {
      try await library.original(of: generated.photo)
    }
  }

  /// As with "Optimize iPhone Storage" while the iPhone is offline: it holds
  /// the Photo's thumbnail, and iCloud Photos alone its Original.
  @Test func theThumbnailOfAPhotoWhoseOriginalIsUnavailableComesFromTheIPhoneAndItsOriginalNever()
    async throws
  {
    let generated = GeneratedPhoto.distinct(1, idPrefix: "photo")[0].originalUnavailable()
    let library = InMemoryPhotoLibrary([generated])

    let thumbnail = try await library.thumbnail(of: generated.photo)

    #expect(pixels(of: thumbnail.image) == thumbnailPixels(of: generated))
    #expect(!thumbnail.fetchedFromICloud)
    await #expect(throws: InMemoryPhotoLibrary.Error.unavailable("photo-1")) {
      try await library.original(of: generated.photo)
    }
  }

  @Test func aPhotoTheInMemoryLibraryDoesNotHoldHasNoOriginal() async {
    let library = InMemoryPhotoLibrary(GeneratedPhoto.distinct(1, idPrefix: "held"))
    let stranger = GeneratedPhoto.distinct(1, idPrefix: "stranger")[0].photo

    await #expect(throws: InMemoryPhotoLibrary.Error.noSuchPhoto("stranger-1")) {
      try await library.original(of: stranger)
    }
  }

  @Test func theInMemoryLibraryRecordsWhichOriginalsWereAskedFor() async throws {
    let generated = GeneratedPhoto.distinct(3, idPrefix: "photo", pixelSize: originalSize)
    let library = InMemoryPhotoLibrary(generated)

    _ = try await library.original(of: generated[2].photo)
    _ = try await library.original(of: generated[0].photo)

    #expect(library.originalRequests == ["photo-3", "photo-1"])
    #expect(library.thumbnailRequests == [])
  }

  /// So that the full-screen view shows its progress while the Original
  /// loads, as one that iOS fetches from iCloud Photos takes a while.
  @Test func aPacedLibraryTakesItsOriginalPaceForEachOriginal() async throws {
    let generated = GeneratedPhoto.distinct(1, idPrefix: "photo", pixelSize: originalSize)
    let library = InMemoryPhotoLibrary(generated, originalPace: .milliseconds(200))

    let took = try await ContinuousClock().measure {
      _ = try await library.original(of: generated[0].photo)
    }

    #expect(took >= .milliseconds(200))
  }

  /// The full-screen view shows its progress first, and then that none came.
  @Test(arguments: [GeneratedPhoto.Availability.unavailable, .originalUnavailable])
  func aPacedLibraryTakesItsOriginalPaceBeforeAnOriginalThatNeverComesFails(
    availability: GeneratedPhoto.Availability
  ) async {
    let photo = GeneratedPhoto.distinct(1, idPrefix: "photo")[0]
    let generated = GeneratedPhoto(photo.photo, image: photo.image, availability: availability)
    let library = InMemoryPhotoLibrary([generated], originalPace: .milliseconds(200))

    let took = await ContinuousClock().measure {
      _ = try? await library.original(of: generated.photo)
    }

    #expect(took >= .milliseconds(200))
  }

  /// The thumbnails' pace is theirs alone: under the wait limit, an Original
  /// of a library paced for ten minutes a thumbnail comes all the same.
  @Test(.waitLimit) func aLibraryPacedForThumbnailsAlonePacesNoOriginal() async throws {
    let generated = GeneratedPhoto.distinct(1, idPrefix: "photo", pixelSize: originalSize)
    let library = InMemoryPhotoLibrary(generated, pace: .seconds(600))

    let original = try await library.original(of: generated[0].photo)

    #expect(original.width == originalSize.width)
  }

  /// Closing the full-screen view cancels the Original it waits for.
  @Test func aPacedOriginalWhoseTaskIsCancelledEndsWithoutTakingItsPace() async {
    let generated = GeneratedPhoto.distinct(1, idPrefix: "photo")
    let library = InMemoryPhotoLibrary(generated, originalPace: .seconds(60))
    let request = Task {
      try await library.original(of: generated[0].photo)
    }

    request.cancel()

    await #expect(throws: CancellationError.self) { try await request.value }
  }

  @Test func aLibraryThatAskedForNoOriginalRecordsNone() async throws {
    let generated = GeneratedPhoto.distinct(1, idPrefix: "photo")
    let library = InMemoryPhotoLibrary(generated)

    _ = try await library.thumbnail(of: generated[0].photo)

    #expect(library.originalRequests == [])
  }

  @Test func aLibraryWithAReadingPaceTakesItToHandOutItsPhotos() async {
    let library = InMemoryPhotoLibrary(
      GeneratedPhoto.distinct(2, idPrefix: "photo"), readingPace: .milliseconds(200))

    let took = await ContinuousClock().measure {
      #expect(await library.photos().count == 2)
    }

    #expect(took >= .milliseconds(200))
  }

  /// The Photos of a library that changes while the app is away: three, an
  /// hour apart, of which the User deletes the second while the app is away,
  /// and takes another an hour after the third.
  private let beforeTheAppLeft = GeneratedPhoto.distinct(3, idPrefix: "photo")
  private let onceTheAppLeft = [
    beforeTheAppLeft[0], beforeTheAppLeft[2],
    .taken(id: "added-1", at: GeneratedPhoto.firstDate + 3 * 3_600, image: GeneratedImage(seed: 4)),
  ]

  @Test func aLibraryThatChangesWhileTheAppIsAwayHoldsItsOwnPhotosUntilTheAppLeaves() async {
    let library = InMemoryPhotoLibrary(
      beforeTheAppLeft, changingWhileTheAppIsAwayTo: onceTheAppLeft)

    #expect(await library.photos().map(\.id) == ["photo-1", "photo-2", "photo-3"])
  }

  @Test func aLibraryThatChangesWhileTheAppIsAwayHoldsTheOtherPhotosOnceTheAppLeft() async {
    let library = InMemoryPhotoLibrary(
      beforeTheAppLeft, changingWhileTheAppIsAwayTo: onceTheAppLeft)

    library.appLeftTheForeground()

    #expect(await library.photos().map(\.id) == ["photo-1", "photo-3", "added-1"])
  }

  @Test func aLibraryThatChangesWhileTheAppIsAwayChangesTheFirstTimeTheAppLeavesAlone() async {
    let library = InMemoryPhotoLibrary(
      beforeTheAppLeft, changingWhileTheAppIsAwayTo: onceTheAppLeft)
    library.appLeftTheForeground()
    library.change(to: beforeTheAppLeft)

    library.appLeftTheForeground()

    #expect(await library.photos().map(\.id) == ["photo-1", "photo-2", "photo-3"])
  }

  @Test func aLibraryWithoutPhotosForWhileTheAppIsAwayKeepsItsOwnOnceTheAppLeft() async {
    let library = InMemoryPhotoLibrary(beforeTheAppLeft)

    library.appLeftTheForeground()

    #expect(await library.photos().map(\.id) == ["photo-1", "photo-2", "photo-3"])
  }

  // Deleting (spec 0002, Deletion), and reading the Photos again right before.

  @Test func theInMemoryLibraryHandsOutThePhotosIdentifiedThatItHoldsInCreationOrder() async {
    let library = InMemoryPhotoLibrary(
      GeneratedPhoto.distinct(3, idPrefix: "photo")
        + GeneratedPhoto.distinct(1, idPrefix: "hidden").map { $0.hidden() })

    #expect(
      await library.photos(identifiedBy: ["photo-3", "photo-1", "hidden-1", "gone"]).map(\.id) == [
        "photo-1", "photo-3",
      ])
  }

  @Test func theInMemoryLibraryHandsOutNoPhotoWhereNoneIsIdentified() async {
    let library = InMemoryPhotoLibrary(GeneratedPhoto.distinct(2, idPrefix: "photo"))

    #expect(await library.photos(identifiedBy: []) == [])
  }

  @Test func underLimitedAccessTheInMemoryLibraryHandsOutOnlyTheSelectedOfThePhotosIdentified()
    async
  {
    let photos = GeneratedPhoto.distinct(3, idPrefix: "photo")
    let library = InMemoryPhotoLibrary(
      [photos[0].selected(), photos[1], photos[2].selected()], access: .limited)

    #expect(
      await library.photos(identifiedBy: ["photo-1", "photo-2"]).map(\.id) == ["photo-1"])
  }

  @Test func whereTheUserAllowsItTheInMemoryLibraryDeletesThePhotosInOneRequest() async {
    let library = InMemoryPhotoLibrary(GeneratedPhoto.distinct(3, idPrefix: "photo"))

    #expect(await library.delete(["photo-1", "photo-3"]) == .deleted)

    #expect(await library.photos().map(\.id) == ["photo-2"])
    #expect(library.deletionRequests == [["photo-1", "photo-3"]])
  }

  @Test func whereTheUserDeclinesTheInMemoryLibraryDeletesNothing() async {
    let library = InMemoryPhotoLibrary(
      GeneratedPhoto.distinct(3, idPrefix: "photo"), deleting: .answeredAtOnce(allowing: false))

    #expect(await library.delete(["photo-1"]) == .declined)

    #expect(await library.photos().map(\.id) == ["photo-1", "photo-2", "photo-3"])
    #expect(library.deletionRequests == [["photo-1"]])
  }

  @MainActor @Test(.waitLimit)
  func anInMemoryLibraryThatAsksWaitsForTheUsersAnswerInTheStandInsQuestion() async throws {
    let library = InMemoryPhotoLibrary(
      GeneratedPhoto.distinct(2, idPrefix: "photo"), deleting: .asks)
    let deleting = Task { await library.delete(["photo-2"]) }
    try #require(await eventually { library.isAskingToDelete })
    #expect(await library.photos().count == 2)

    library.answerTheQuestionToDelete(allowing: true)

    #expect(await deleting.value == .deleted)
    #expect(!library.isAskingToDelete)
    #expect(await library.photos().map(\.id) == ["photo-1"])
  }

  @MainActor @Test(.waitLimit)
  func anInMemoryLibraryThatAsksDeletesNothingWhereTheUserAnswersDontAllow() async throws {
    let library = InMemoryPhotoLibrary(
      GeneratedPhoto.distinct(2, idPrefix: "photo"), deleting: .asks)
    let deleting = Task { await library.delete(["photo-2"]) }
    try #require(await eventually { library.isAskingToDelete })

    library.answerTheQuestionToDelete(allowing: false)

    #expect(await deleting.value == .declined)
    #expect(await library.photos().count == 2)
  }

  @MainActor @Test(.waitLimit)
  func anInMemoryLibraryThatFailsOnceAllowedGivesItsReasonAndDeletesNothing() async throws {
    let library = InMemoryPhotoLibrary(
      GeneratedPhoto.distinct(2, idPrefix: "photo"), deleting: .failsOnceAllowed(reason: "Busy"))
    let deleting = Task { await library.delete(["photo-2"]) }
    try #require(await eventually { library.isAskingToDelete })

    library.answerTheQuestionToDelete(allowing: true)

    #expect(await deleting.value == .failed(reason: "Busy"))
    #expect(await library.photos().count == 2)
  }

  @Test(arguments: [
    (InMemoryPhotoLibrary.Deleting.asks, true),
    (.failsOnceAllowed(reason: "Busy"), true),
    (.neverAsks, false),
    (.answeredAtOnce(allowing: true), false),
  ])
  func theStandInsQuestionShowsWhereTheInMemoryLibraryAsks(
    deleting: InMemoryPhotoLibrary.Deleting, shows: Bool
  ) {
    #expect(InMemoryPhotoLibrary([], deleting: deleting).showsTheQuestionToDelete == shows)
  }

  @Test func theInMemoryLibraryChangesRightBeforeDeletingOnceTheAppReadsPhotosByIdentifier()
    async
  {
    let photos = GeneratedPhoto.distinct(3, idPrefix: "photo")
    let changed = [photos[0], photos[1].changed(isFavorite: true)]
    let library = InMemoryPhotoLibrary(photos, changingRightBeforeDeletingTo: changed)
    #expect(await library.photos().count == 3)

    let read = await library.photos(identifiedBy: ["photo-2", "photo-3"])

    #expect(read.map(\.id) == ["photo-2"])
    #expect(read.first?.isFavorite == true)
    #expect(await library.photos().map(\.id) == ["photo-1", "photo-2"])
  }
#endif
