// The Library Model under test runs on the Stand-ins, which exist in debug
// builds only.
#if DEBUG
  import PhotoDupCleanerCore
  import Testing

  @MainActor
  @Test(arguments: [LibraryAccess.notYetAsked, .full, .limited, .denied, .restricted])
  func theModelExposesTheAccessOfItsLibrary(access: LibraryAccess) throws {
    let model = try model(of: GeneratedPhoto.distinct(3, idPrefix: "photo"), access: access)

    #expect(model.access == access)
  }

  @MainActor
  @Test(arguments: [
    (LibraryAccess.notYetAsked, false), (.full, false), (.limited, false), (.denied, true),
    (.restricted, true),
  ])
  func theModelIsWithoutAccessOnlyWhereTheUserDeniedItOrItIsRestricted(
    access: LibraryAccess, isWithoutAccess: Bool
  ) throws {
    let model = try model(of: GeneratedPhoto.distinct(3, idPrefix: "photo"), access: access)

    #expect(model.isWithoutAccess == isWithoutAccess)
  }

  @MainActor @Test func aModelOfALibraryNotYetAskedAsksForNoAccessBeforeTheFirstScan() throws {
    let library = InMemoryPhotoLibrary(
      GeneratedPhoto.distinct(3, idPrefix: "photo"), access: .notYetAsked)

    let model = LibraryModel(
      library: library, analyzer: StandInAnalyzer(), store: try SwiftDataStore())

    #expect(library.fullAccessRequests == 0)
    #expect(model.access == .notYetAsked)
    #expect(model.scanState == .idle)
  }

  @MainActor @Test func theFirstScanAsksForFullAccessAndOnceItIsGrantedScansTheLibrary()
    async throws
  {
    let library = InMemoryPhotoLibrary(
      GeneratedPhoto.distinct(3, idPrefix: "photo"), access: .notYetAsked, whenAsked: .full)
    let model = LibraryModel(
      library: library, analyzer: StandInAnalyzer(), store: try SwiftDataStore())

    await model.scan()

    #expect(library.fullAccessRequests == 1)
    #expect(model.access == .full)
    #expect(model.scanState == .complete)
    #expect(model.photosAnalyzed == 3)
  }

  @MainActor @Test func aScanAfterTheUserGrantedAccessAsksNoMore() async throws {
    let library = InMemoryPhotoLibrary(
      GeneratedPhoto.distinct(3, idPrefix: "photo"), access: .notYetAsked, whenAsked: .full)
    let model = LibraryModel(
      library: library, analyzer: StandInAnalyzer(), store: try SwiftDataStore())
    await model.scan()

    await model.scan()

    #expect(library.fullAccessRequests == 1)
    #expect(model.scanState == .complete)
  }

  @MainActor @Test(arguments: [LibraryAccess.full, .limited])
  func aScanWithAccessGrantedBeforeAsksForNone(access: LibraryAccess) async throws {
    let library = InMemoryPhotoLibrary(
      GeneratedPhoto.distinct(3, idPrefix: "photo"), access: access)
    let model = LibraryModel(
      library: library, analyzer: StandInAnalyzer(), store: try SwiftDataStore())

    await model.scan()

    #expect(library.fullAccessRequests == 0)
    #expect(model.access == access)
    #expect(model.scanState == .complete)
  }

  @MainActor @Test func underLimitedAccessAScanAnalyzesOnlyTheSelectedPhotos() async throws {
    let photos = GeneratedPhoto.distinct(6, idPrefix: "photo")
    let library = InMemoryPhotoLibrary(
      photos.enumerated().map { index, photo in index.isMultiple(of: 3) ? photo.selected() : photo
      },
      access: .limited)
    let store = try SwiftDataStore()
    let model = LibraryModel(library: library, analyzer: StandInAnalyzer(), store: store)

    await model.scan()

    #expect(model.scanState == .complete)
    #expect(model.photosInLibrary == 2)
    #expect(model.photosAnalyzed == 2)
    #expect(Set(library.thumbnailRequests) == ["photo-1", "photo-4"])
    #expect(try await store.analyses().map(\.photoID) == ["photo-1", "photo-4"])
  }

  @MainActor @Test func afterTheUserSelectsMorePhotosTheNextScanAnalyzesThoseToo() async throws {
    let photos = GeneratedPhoto.distinct(4, idPrefix: "photo")
    let library = InMemoryPhotoLibrary(
      [photos[0].selected(), photos[1].selected(), photos[2], photos[3]], access: .limited)
    let model = LibraryModel(
      library: library, analyzer: StandInAnalyzer(), store: try SwiftDataStore())
    await model.scan()

    library.select(["photo-1", "photo-2", "photo-4"])
    await model.scan()

    #expect(model.photosInLibrary == 3)
    #expect(model.photosAnalyzed == 3)
    #expect(library.thumbnailRequests.count == 3)
    #expect(library.thumbnailRequests.last == "photo-4")
  }

  @MainActor @Test func onTheStandInsTheModelOffersTheStandInsDialogsOverTheirLibrary() throws {
    let library = InMemoryPhotoLibrary(
      GeneratedPhoto.distinct(3, idPrefix: "photo"), access: .limited)
    let model = LibraryModel(
      library: library, analyzer: StandInAnalyzer(), store: try SwiftDataStore())

    guard case .standIn(let answered) = model.accessDialogs else {
      Issue.record("The model leaves the Stand-ins' Access to iOS's dialogs.")
      return
    }
    #expect(answered === library)
  }

  @MainActor @Test func aLibraryOtherThanTheStandInsLeavesItsAccessToIOSsDialogs() throws {
    let model = LibraryModel(
      library: HeldLibrary(InMemoryPhotoLibrary([]), letThrough: 1), analyzer: StandInAnalyzer(),
      store: try SwiftDataStore())

    guard case .system = model.accessDialogs else {
      Issue.record("The model offers the Stand-ins' dialogs over another library.")
      return
    }
  }

  @MainActor @Test func underLimitedAccessWithNoPhotoSelectedAScanCompletesWithNothingAnalyzed()
    async throws
  {
    let model = try model(of: GeneratedPhoto.distinct(3, idPrefix: "photo"), access: .limited)

    await model.scan()

    #expect(model.scanState == .complete)
    #expect(model.photosInLibrary == 0)
    #expect(model.photosAnalyzed == 0)
  }

  @MainActor @Test(arguments: [LibraryAccess.denied, .restricted])
  func withoutAccessTheModelOffersNoScanAndAScanReadsNothing(access: LibraryAccess)
    async throws
  {
    let library = InMemoryPhotoLibrary(
      GeneratedPhoto.distinct(3, idPrefix: "photo"), access: access)
    let model = LibraryModel(
      library: library, analyzer: StandInAnalyzer(), store: try SwiftDataStore())
    #expect(!model.canStartScan)

    await model.scan()

    #expect(library.fullAccessRequests == 0)
    #expect(library.thumbnailRequests.isEmpty)
    #expect(model.access == access)
    #expect(model.scanState == .idle)
    #expect(model.photosInLibrary == 0)
  }

  @MainActor @Test(arguments: [LibraryAccess.denied, .restricted])
  func whenTheUserIsAskedAndGrantsNoAccessTheScanDoesNotRunAndNoneIsOffered(
    answer: LibraryAccess
  ) async throws {
    let library = InMemoryPhotoLibrary(
      GeneratedPhoto.distinct(3, idPrefix: "photo"), access: .notYetAsked, whenAsked: answer)
    let model = LibraryModel(
      library: library, analyzer: StandInAnalyzer(), store: try SwiftDataStore())

    await model.scan()

    #expect(library.fullAccessRequests == 1)
    #expect(library.thumbnailRequests.isEmpty)
    #expect(model.access == answer)
    #expect(model.scanState == .idle)
    #expect(!model.canStartScan)
  }

  @MainActor @Test(arguments: [LibraryAccess.full, .limited])
  func readingTheAccessAgainTakesWhatTheUserChangedInSettings(access: LibraryAccess) throws {
    let library = InMemoryPhotoLibrary(
      GeneratedPhoto.distinct(3, idPrefix: "photo"), access: .denied)
    let model = LibraryModel(
      library: library, analyzer: StandInAnalyzer(), store: try SwiftDataStore())
    library.changeAccess(to: access)
    #expect(model.access == .denied)

    model.refreshAccess()

    #expect(model.access == access)
    #expect(model.canStartScan)
    #expect(library.fullAccessRequests == 0)
  }

  @MainActor @Test(.waitLimit, arguments: [LibraryAccess.denied, .restricted])
  func aPausedScanWhoseAccessWasTakenAwayStaysPausedAndReadsNothingWhenTheAppReturns(
    access: LibraryAccess
  ) async throws {
    let library = InMemoryPhotoLibrary(GeneratedPhoto.distinct(12, idPrefix: "photo"))
    let (model, analyzer, paused) = try await scanCaught(after: 5, in: library)
    model.pause()
    await paused.value
    analyzer.letGo()
    let requestsBefore = library.thumbnailRequests.count
    library.changeAccess(to: access)

    await model.resume()

    #expect(model.scanState == .paused)
    #expect(model.access == access)
    #expect(model.isWithoutAccess)
    #expect(library.thumbnailRequests.count == requestsBefore)
    #expect(model.photosAnalyzed == 5)
  }

  @MainActor @Test(.waitLimit)
  func aPausedScanResumesOnceTheAccessThatWasTakenAwayIsBack() async throws {
    let library = InMemoryPhotoLibrary(GeneratedPhoto.distinct(12, idPrefix: "photo"))
    let (model, analyzer, paused) = try await scanCaught(after: 5, in: library)
    model.pause()
    await paused.value
    analyzer.letGo()
    library.changeAccess(to: .denied)
    await model.resume()
    library.changeAccess(to: .full)

    await model.resume()

    #expect(model.access == .full)
    #expect(model.scanState == .complete)
    #expect(model.photosAnalyzed == 12)
  }

  @MainActor @Test func readingTheAccessOfALibraryNotYetAskedAsksNothing() throws {
    let library = InMemoryPhotoLibrary(
      GeneratedPhoto.distinct(3, idPrefix: "photo"), access: .notYetAsked)
    let model = LibraryModel(
      library: library, analyzer: StandInAnalyzer(), store: try SwiftDataStore())

    model.refreshAccess()

    #expect(model.access == .notYetAsked)
    #expect(library.fullAccessRequests == 0)
  }

  @MainActor @Test(.waitLimit)
  func whileTheUserIsAskedTheModelSaysSoAndOffersNoScanAndAScanStartedThenAsksNothing()
    async throws
  {
    // The User answers only once the test does, as in an alert.
    let library = InMemoryPhotoLibrary(
      GeneratedPhoto.distinct(3, idPrefix: "photo"), access: .notYetAsked, whenAsked: nil)
    let model = LibraryModel(
      library: library, analyzer: StandInAnalyzer(), store: try SwiftDataStore())
    #expect(!model.isAskingForAccess)

    let first = Task { await model.scan() }
    #expect(await eventually { model.isAskingForAccess })
    #expect(!model.canStartScan)
    let second = Task { await model.scan() }
    // Gives the second start the main actor, which it would use to begin.
    try await Task.sleep(for: .milliseconds(50))

    #expect(model.access == .notYetAsked)
    #expect(model.scanState == .idle)
    library.answer(.full)
    await first.value
    await second.value
    #expect(!model.isAskingForAccess)
    #expect(library.fullAccessRequests == 1)
    #expect(model.access == .full)
    #expect(model.scanState == .complete)
    #expect(library.thumbnailRequests.count == 3)
  }
#endif
