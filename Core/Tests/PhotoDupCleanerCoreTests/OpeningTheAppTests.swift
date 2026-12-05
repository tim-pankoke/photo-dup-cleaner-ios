// The Library Model under test runs on the Stand-ins, which exist in debug
// builds only.
#if DEBUG
  import Foundation
  import PhotoDupCleanerCore
  import Testing

  // The stored Photo Groups, the library check and the last Scan's outcome
  // (spec 0002, The Library Model): what the app shows when it opens, at
  // launch and on each return to the foreground.

  @MainActor @Test func aScanKeepsItsPhotoGroupsInTheStoreWithWhatTheScreensShowOfThem()
    async throws
  {
    let store = try SwiftDataStore()
    let model = try model(of: Fixture.favoritesAndEdited.photos, store: store)

    await model.scan()
    await model.waitUntilTheStoreKeepsWhatItShows()

    try #require(model.photoGroups.count == 3)
    #expect(try await store.photoGroups() == model.photoGroups)
  }

  @MainActor @Test func theStoreKeepsAPhotoGroupWithTheKeepersTheUserChose() async throws {
    let (model, _, _, store) = try await scanned(Fixture.copiesFarApart.photos)
    let marked = "copies-far-apart-copy-1"
    try #require(model.photoGroups.first?.keeps(marked) == false)

    try #require(await model.toggleKeeper(marked, in: copiesFarApart) == nil)
    await model.waitUntilTheStoreKeepsWhatItShows()

    let stored = try await store.photoGroups()
    #expect(stored.first?.keeps(marked) == true)
    #expect(stored == model.photoGroups)
  }

  /// Expects the model to show the Photo Groups given when the app launches
  /// on the store given and the library of the Photos given: as they are
  /// while the store holds back the Decisions it keeps, and with the same
  /// Photos, Keepers and marks once the model is open, grouped again from
  /// the stored Analyses, whose scores may differ in their last digit.
  @MainActor
  private func expectTheLaunch(
    on store: SwiftDataStore, of photos: [GeneratedPhoto], toShow shown: [PhotoGroup],
    sourceLocation: SourceLocation = #_sourceLocation
  ) async throws {
    let held = StoreHeldAfterItsFirstReading(store, holding: .decisions)
    let launched = try model(of: photos, store: held)
    let opening = Task { await launched.open() }
    try #require(await eventually { held.isHolding }, sourceLocation: sourceLocation)

    #expect(launched.photoGroups == shown, sourceLocation: sourceLocation)
    held.letGo()
    await opening.value
    #expect(launched.photoGroups.map(\.id) == shown.map(\.id), sourceLocation: sourceLocation)
    #expect(
      launched.photoGroups.map(\.keepers) == shown.map(\.keepers), sourceLocation: sourceLocation)
    #expect(
      launched.photoGroups.map(\.hasChangedSinceItsDecision)
        == shown.map(\.hasChangedSinceItsDecision), sourceLocation: sourceLocation)
  }

  @MainActor @Test(.waitLimit)
  func atLaunchTheStoredPhotoGroupsShowWithTheKeepersTheUserChoseBeforeTheDecisionsAreRead()
    async throws
  {
    let photos = Fixture.copiesFarApart.photos
    let (scanned, _, _, store) = try await scanned(photos)
    try #require(await scanned.toggleKeeper("copies-far-apart-copy-1", in: copiesFarApart) == nil)
    await scanned.waitUntilTheStoreKeepsWhatItShows()

    try await expectTheLaunch(on: store, of: photos, toShow: scanned.photoGroups)
  }

  /// The User's Decision holds the first copy of the copies-far-apart
  /// Fixture, which they deleted since in Photos.
  @MainActor @Test(.waitLimit)
  func atLaunchAStoredPhotoGroupThatChangedSinceItsDecisionShowsSoBeforeTheDecisionsAreRead()
    async throws
  {
    let (scanned, library, _, store) = try await scanned(Fixture.copiesFarApart.photos)
    try #require(await scanned.toggleKeeper("copies-far-apart-copy-1", in: copiesFarApart) == nil)
    let left = copiesFarApart(lessThose: ["copies-far-apart-copy-1"])
    scanned.leaveTheForeground()
    library.change(to: left)
    await scanned.open()
    try #require(scanned.photoGroups.map(\.hasChangedSinceItsDecision) == [true])
    await scanned.waitUntilTheStoreKeepsWhatItShows()

    try await expectTheLaunch(on: store, of: left, toShow: scanned.photoGroups)
  }

  @MainActor @Test(.waitLimit) func atLaunchTheStoredPhotoGroupsShowBeforeTheLibraryIsRead()
    async throws
  {
    let photos = Fixture.copiesFarApart.photos
    let library = HeldLibrary(InMemoryPhotoLibrary(photos))
    let model = LibraryModel(
      library: library, analyzer: StandInAnalyzer(), store: try await storeScanned(photos))

    let opening = Task { await model.open() }

    #expect(await eventually { model.photoGroups.map(\.id) == [copiesFarApart] })
    #expect(model.libraryCheck == .checking)
    library.letGo()
    await opening.value
  }

  @MainActor @Test(.waitLimit)
  func atLaunchTheSettingsKeptLeaveTheStoredPhotoGroupsShownWhileTheLibraryIsRead() async throws {
    let photos = Fixture.copiesFarApart.photos
    let (scanned, _, _, store) = try await scanned(photos)
    scanned.settings.grouping.similarityThreshold = DefaultThreshold.loosestSimilarity
    await scanned.waitUntilTheSettingsApply()
    await scanned.waitUntilTheStoreKeepsWhatItShows()
    let library = HeldLibrary(InMemoryPhotoLibrary(photos))
    let model = LibraryModel(library: library, analyzer: StandInAnalyzer(), store: store)

    let opening = Task { await model.open() }
    try #require(await eventually { library.isHolding })
    await model.waitUntilTheSettingsApply()

    #expect(model.photoGroups.map(\.id) == [copiesFarApart])
    library.letGo()
    await opening.value
  }

  @MainActor @Test(.waitLimit) func whileTheModelChecksTheLibraryAStoredPhotoGroupCanBeChanged()
    async throws
  {
    let photos = Fixture.copiesFarApart.photos
    let library = HeldLibrary(InMemoryPhotoLibrary(photos))
    let model = LibraryModel(
      library: library, analyzer: StandInAnalyzer(), store: try await storeScanned(photos))
    let opening = Task { await model.open() }
    try #require(await eventually { library.isHolding })
    let stored = try #require(model.photoGroups.first)
    let marked = "copies-far-apart-copy-1"
    try #require(!stored.keeps(marked))

    let refusal = await model.toggleKeeper(marked, in: stored.id)

    #expect(refusal == nil)
    #expect(model.photoGroups.first?.keeps(marked) == true)
    #expect(model.libraryCheck == .checking)
    library.letGo()
    await opening.value
    #expect(model.photoGroups.first?.keeps(marked) == true)
  }

  @MainActor @Test(.waitLimit)
  func theFirstLaunchAfterTheUpdateChecksUntilThePhotoGroupsAreFormedFromTheStoredAnalyses()
    async throws
  {
    let photos = Fixture.copiesFarApart.photos
    let library = HeldLibrary(InMemoryPhotoLibrary(photos))
    let model = LibraryModel(
      library: library, analyzer: StandInAnalyzer(),
      store: try await storeOfAnEarlierVersion(scanning: photos))

    let opening = Task { await model.open() }
    try #require(await eventually { library.isHolding })

    #expect(model.photoGroups.isEmpty)
    #expect(model.libraryCheck == .checking)
    #expect(!model.showsEmptyState)
    #expect(!model.showsNoSimilarPhotosFound)
    #expect(model.canStartScan)
    library.letGo()
    await opening.value
    #expect(model.photoGroups.map(\.id) == [copiesFarApart])
    #expect(model.libraryCheck == .upToDate)
  }

  /// No Scan outcome is kept, which counts as none yet, so that the screen
  /// offers the Scan beside the Photo Groups formed.
  @MainActor @Test
  func theFirstLaunchAfterTheUpdateOffersAScanBesideThePhotoGroupsFormedFromTheStoredAnalyses()
    async throws
  {
    let photos = Fixture.copiesFarApart.photos
    let model = try model(of: photos, store: try await storeOfAnEarlierVersion(scanning: photos))

    await model.open()

    #expect(model.lastScanOutcome == .noneYet)
    #expect(model.photoGroups.map(\.id) == [copiesFarApart])
    #expect(model.canStartScan)
    #expect(!model.showsEmptyState)
  }

  @MainActor @Test func untilTheAppOpensItTheModelChecksTheLibrary() throws {
    #expect(try model(of: Fixture.copiesFarApart.photos).libraryCheck == .checking)
  }

  @MainActor @Test func onceTheModelHasReadTheLibraryAtLaunchItIsUpToDate() async throws {
    let photos = Fixture.copiesFarApart.photos
    let model = try model(of: photos, store: try await storeScanned(photos))

    await model.open()

    #expect(model.libraryCheck == .upToDate)
  }

  @MainActor @Test(.waitLimit)
  func onEachReturnToTheForegroundTheModelChecksTheLibraryUntilItHasReadIt() async throws {
    let photos = Fixture.copiesFarApart.photos
    let library = HeldLibrary(InMemoryPhotoLibrary(photos), letThrough: 1)
    let model = LibraryModel(
      library: library, analyzer: StandInAnalyzer(), store: try await storeScanned(photos))
    await model.open()

    model.leaveTheForeground()
    let returning = Task { await model.open() }
    try #require(await eventually { library.isHolding })

    #expect(model.libraryCheck == .checking)
    #expect(model.photoGroups.map(\.id) == [copiesFarApart])
    library.letGo()
    await returning.value
    #expect(model.libraryCheck == .upToDate)
  }

  /// As where the scene turns active at launch beside the launch's own
  /// opening, or once iOS's alert for Access is answered: the app has not
  /// left the foreground, and the model checks nothing again.
  @MainActor @Test
  func anOpeningWithoutALeaveOfTheForegroundSinceTheLastOneChecksNothing() async throws {
    let photos = Fixture.copiesFarApart.photos
    let (model, library) = try modelAndLibrary(of: photos, store: try await storeScanned(photos))
    await model.open()

    library.change(to: copiesFarApart(lessThose: ["copies-far-apart-copy-1"]))
    await model.open()

    #expect(model.photoGroups.map(\.id) == [copiesFarApart])
    #expect(model.libraryCheck == .upToDate)
  }

  @MainActor @Test func onceTheAppLeftTheForegroundTheNextOpeningChecksTheLibraryAgain()
    async throws
  {
    let photos = Fixture.copiesFarApart.photos
    let (model, library) = try modelAndLibrary(of: photos, store: try await storeScanned(photos))
    await model.open()

    model.leaveTheForeground()
    library.change(to: copiesFarApart(lessThose: ["copies-far-apart-copy-1"]))
    await model.open()

    #expect(model.photoGroups.map(\.id) == [copiesFarApartLessTheFirstCopy])
  }

  @MainActor @Test(.waitLimit)
  func leavingTheForegroundPausesTheRunningScanWhichTheNextOpeningResumes() async throws {
    let (model, analyzer, scan) = try await scanCaught(after: 1, of: Fixture.small.photos)

    model.leaveTheForeground()
    await scan.value
    #expect(model.scanState == .paused)
    analyzer.letGo()
    await model.open()

    #expect(model.scanState == .complete)
    #expect(model.photosAnalyzed == model.photosInLibrary)
  }

  /// As where the app returns to the foreground while it still checks the
  /// library at launch: the second opening checks it after the first.
  @MainActor @Test(.waitLimit)
  func twoOpeningsAtOnceLeaveThePhotoGroupsOfTheLibraryAsTheSecondFoundIt()
    async throws
  {
    let photos = Fixture.copiesFarApart.photos
    let inMemory = InMemoryPhotoLibrary(photos)
    let library = HeldLibrary(inMemory)
    let model = LibraryModel(
      library: library, analyzer: StandInAnalyzer(), store: try await storeScanned(photos))

    let first = Task { await model.open() }
    try #require(await eventually { library.isHolding })
    inMemory.change(to: copiesFarApart(lessThose: ["copies-far-apart-copy-1"]))
    model.leaveTheForeground()
    let second = Task { await model.open() }
    library.letGo()
    await first.value
    await second.value

    #expect(model.photoGroups.map(\.id) == [copiesFarApartLessTheFirstCopy])
    #expect(model.libraryCheck == .upToDate)
  }

  @MainActor @Test(.waitLimit)
  func whileTheModelChecksTheLibraryTheScreenSaysCheckingForChangesUntilItIsUpToDate()
    async throws
  {
    let photos = Fixture.copiesFarApart.photos
    let library = HeldLibrary(InMemoryPhotoLibrary(photos))
    let model = LibraryModel(
      library: library, analyzer: StandInAnalyzer(), store: try await storeScanned(photos))

    let opening = Task { await model.open() }
    try #require(await eventually { library.isHolding })

    #expect(model.showsCheckingForChanges)
    library.letGo()
    await opening.value
    #expect(!model.showsCheckingForChanges)
  }

  /// A Scan that has not yet read the library, as the first Scan's tap
  /// before the app opened the model: its status shows in place of the
  /// library check's.
  @MainActor @Test(.waitLimit)
  func whileAScanRunsTheScreenDoesNotSayCheckingForChanges() async throws {
    let library = HeldLibrary(InMemoryPhotoLibrary(Fixture.small.photos))
    let model = LibraryModel(
      library: library, analyzer: StandInAnalyzer(), store: try SwiftDataStore())

    let scan = Task { await model.scan() }
    try #require(await eventually { library.isHolding })

    #expect(model.libraryCheck == .checking)
    #expect(!model.showsCheckingForChanges)
    library.letGo()
    await scan.value
  }

  @MainActor @Test func aScanThatHasReadTheLibraryLeavesTheModelUpToDate() async throws {
    let model = try model(of: Fixture.copiesFarApart.photos)

    await model.scan()

    #expect(model.libraryCheck == .upToDate)
  }

  @MainActor @Test(.waitLimit)
  func aScanCancelledOnceItHasReadTheLibraryLeavesTheModelUpToDate() async throws {
    let (model, analyzer, scan) = try await scanCaught(after: 1, of: Fixture.small.photos)

    model.cancel()
    analyzer.letGo()
    await scan.value

    #expect(model.libraryCheck == .upToDate)
  }

  /// The copies-far-apart Fixture's Photos, less those identified, as the
  /// library holds them once the User deleted those in Photos.
  private func copiesFarApart(lessThose gone: Set<Photo.ID>) -> [GeneratedPhoto] {
    Fixture.copiesFarApart.photos.filter { !gone.contains($0.photo.id) }
  }

  /// When the app opens the model in a test.
  enum Opening: CaseIterable {
    /// At launch, on the store a complete Scan left.
    case atLaunch
    /// On its return to the foreground, after a complete Scan.
    case onItsReturn
  }

  /// The model once the app has opened it as given, after a complete Scan of
  /// the Photos given, where the library holds those given second in their
  /// place, as the User changed it in Photos meanwhile, and the Photos the
  /// Check analyzed since that Scan, as the library handed out their
  /// thumbnails to the analyzer.
  @MainActor
  private func opened(
    _ opening: Opening, afterAScanOf scanned: [GeneratedPhoto], changedTo changed: [GeneratedPhoto]
  ) async throws -> (model: LibraryModel, analyzed: Set<Photo.ID>) {
    let analyzer = WatchedAnalyzer()
    let (model, library) = try modelAndLibrary(
      of: scanned, analyzer: analyzer,
      store: opening == .atLaunch ? try await storeScanned(scanned) : nil)
    if opening == .onItsReturn {
      await model.open()
      await model.scan()
      model.leaveTheForeground()
    }
    let (calls, thumbnails) = (analyzer.calls, library.thumbnailRequests.count)

    library.change(to: changed)
    await model.open()

    try #require(model.libraryCheck == .upToDate)
    let requested = library.thumbnailRequests.dropFirst(thumbnails)
    try #require(analyzer.calls - calls == requested.count)
    return (model, Set(requested))
  }

  @MainActor @Test(arguments: Opening.allCases)
  func aPhotoGoneMeanwhileDropsFromItsPhotoGroupWithoutAnalyzingAnything(_ opening: Opening)
    async throws
  {
    let (model, analyzed) = try await opened(
      opening, afterAScanOf: Fixture.copiesFarApart.photos,
      changedTo: copiesFarApart(lessThose: ["copies-far-apart-copy-1"]))

    #expect(model.photoGroups.map(\.id) == [copiesFarApartLessTheFirstCopy])
    #expect(analyzed.isEmpty)
  }

  @MainActor @Test(arguments: Opening.allCases)
  func aPhotoGroupLeftWithOnePhotoIsGone(_ opening: Opening) async throws {
    let (model, analyzed) = try await opened(
      opening, afterAScanOf: Fixture.copiesFarApart.photos,
      changedTo: copiesFarApart(lessThose: ["copies-far-apart-copy-1", "copies-far-apart-copy-2"]))

    #expect(model.photoGroups.isEmpty)
    #expect(analyzed.isEmpty)
  }

  @MainActor @Test(arguments: Opening.allCases)
  func anUnchangedLibraryLeavesThePhotoGroupsAsTheyWere(_ opening: Opening) async throws {
    let photos = Fixture.copiesFarApart.photos

    let (model, analyzed) = try await opened(opening, afterAScanOf: photos, changedTo: photos)

    #expect(model.photoGroups.map(\.id) == [copiesFarApart])
    #expect(analyzed.isEmpty)
  }

  /// The library check drops only the Photos that are gone: one edited
  /// stays, as its Analysis describes it, until the Check analyzes it again
  /// (`CheckTests`), alone; the edit left what it shows as it was, and so it
  /// stays in its Photo Group.
  @MainActor @Test(arguments: Opening.allCases)
  func aPhotoEditedMeanwhileStaysInItsPhotoGroupOnceTheCheckAnalyzedItAgain(_ opening: Opening)
    async throws
  {
    let photos = Fixture.copiesFarApart.photos
    let edited = "copies-far-apart-copy-1"

    let (model, analyzed) = try await opened(
      opening, afterAScanOf: photos,
      changedTo: photos.map { $0.photo.id == edited ? $0.edited() : $0 })

    #expect(model.photoGroups.map(\.id) == [copiesFarApart])
    #expect(analyzed == [edited])
  }

  /// A Photo Group of two Photos, one of which the User marked a favorite in
  /// Photos since, which changes its modification date
  /// (`docs/research/vision-photokit-swiftdata-in-tests.md`), so that the
  /// Check analyzes it again: the Photo Group stays, with the favorite among
  /// its Keepers, as the library holds it now, and the screen never says "No
  /// similar photos found".
  @MainActor @Test(arguments: Opening.allCases)
  func aPhotoMarkedAFavoriteMeanwhileStaysInItsPhotoGroupAsAKeeper(_ opening: Opening)
    async throws
  {
    let twoCopies = copiesFarApart(lessThose: ["copies-far-apart-copy-1"])
    let favorite = "copies-far-apart-copy-2"

    let (model, analyzed) = try await opened(
      opening, afterAScanOf: twoCopies,
      changedTo: twoCopies.map {
        $0.photo.id == favorite
          ? $0.changed(modificationDate: $0.photo.modificationDate + 60, isFavorite: true) : $0
      })

    #expect(analyzed == [favorite])
    #expect(model.photoGroups.map(\.id) == [copiesFarApartLessTheFirstCopy])
    #expect(model.photoGroups.first?.keeps(favorite) == true)
    #expect(!model.showsNoSimilarPhotosFound)
  }

  /// The model launched after an update that raised `Analysis.currentVersion`
  /// on the store of a complete Scan of the Photos given, where the library
  /// holds those given second in their place, as the User changed it in
  /// Photos meanwhile: the model, its library and its analyzer, watched.
  @MainActor
  private func launchedAfterAnUpdateThatRaisedTheAnalysisVersion(
    afterAScanOf scanned: [GeneratedPhoto], changedTo changed: [GeneratedPhoto]? = nil
  ) async throws -> (model: LibraryModel, library: InMemoryPhotoLibrary, analyzer: WatchedAnalyzer)
  {
    let (library, analyzer) = (InMemoryPhotoLibrary(changed ?? scanned), WatchedAnalyzer())
    let launched = LibraryModel(
      library: library, analyzer: analyzer, store: try await storeScanned(scanned),
      analysisVersion: Analysis.currentVersion + 1)
    return (launched, library, analyzer)
  }

  /// As after an update that raised `Analysis.currentVersion`: the store
  /// keeps the Analyses of the version before, whose Distances to those the
  /// model makes cannot be measured, so the library check leaves their
  /// Photos out, and the app no longer knows that no Photo Group is left.
  /// The Check leaves them to the next Scan, which the User starts, and keeps
  /// their Analyses, so that the next opening analyzes none of them either.
  /// The Fixtures are one in which the complete Scan found no Photo Group,
  /// and one in which it found one.
  @MainActor @Test(arguments: [Fixture.small.name, Fixture.copiesFarApart.name])
  func atLaunchAfterAnUpdateThatRaisedTheAnalysisVersionTheCheckLeavesEveryPhotoToTheNextScan(
    _ fixture: String
  ) async throws {
    let photos = try #require(Fixture.named(fixture)).photos
    let (launched, library, analyzer) = try await launchedAfterAnUpdateThatRaisedTheAnalysisVersion(
      afterAScanOf: photos)

    await launched.open()
    #expect(analyzer.calls == 0)
    #expect(library.thumbnailRequests.isEmpty)
    #expect(launched.lastScanOutcome == .complete)
    #expect(launched.photoGroups.isEmpty)
    #expect(!launched.showsNoSimilarPhotosFound)
    launched.leaveTheForeground()
    await launched.open()

    #expect(analyzer.calls == 0)
    #expect(!launched.showsNoSimilarPhotosFound)
  }

  @MainActor @Test
  func aCompleteScanAfterAnUpdateThatRaisedTheAnalysisVersionSaysNoSimilarPhotosFoundAgain()
    async throws
  {
    let (launched, _, _) = try await launchedAfterAnUpdateThatRaisedTheAnalysisVersion(
      afterAScanOf: Fixture.small.photos)
    await launched.open()

    await launched.scan()

    #expect(launched.showsNoSimilarPhotosFound)
  }

  /// A Photo whose Analysis carries the version before, which the User
  /// edited since, is an edited Photo, which the Check analyzes.
  @MainActor @Test
  func afterAnUpdateThatRaisedTheAnalysisVersionTheCheckAnalyzesAPhotoEditedSince() async throws {
    let photos = Fixture.copiesFarApart.photos
    let edited = "copies-far-apart-copy-1"
    let (launched, library, _) = try await launchedAfterAnUpdateThatRaisedTheAnalysisVersion(
      afterAScanOf: photos, changedTo: photos.map { $0.photo.id == edited ? $0.edited() : $0 })

    await launched.open()

    #expect(library.thumbnailRequests == [edited])
    #expect(launched.photosAnalyzed == 1)
    #expect(!launched.showsNoSimilarPhotosFound)
  }

  /// Where the User edited every Photo of the small Fixture since, the Check
  /// analyzes each, and leaves none out: the app knows again that no Photo
  /// Group is left.
  @MainActor @Test
  func
    afterAnUpdateThatRaisedTheAnalysisVersionACheckThatAnalyzedEveryPhotoSaysNoSimilarPhotosFound()
    async throws
  {
    let photos = Fixture.small.photos
    let (launched, _, analyzer) = try await launchedAfterAnUpdateThatRaisedTheAnalysisVersion(
      afterAScanOf: photos, changedTo: photos.map { $0.edited() })

    await launched.open()

    #expect(analyzer.calls == launched.photosInLibrary)
    #expect(launched.showsNoSimilarPhotosFound)
  }

  /// After an update that raised `Analysis.currentVersion`, where the User
  /// deleted every Photo of the small Fixture since the launch, the Photo
  /// Groups leave none out on the next return, whose Check analyzes nothing:
  /// the app knows again that no Photo Group is left.
  @MainActor @Test
  func onceThePhotosOfAnAnalysisVersionBeforeAreGoneTheScreenSaysNoSimilarPhotosFoundAgain()
    async throws
  {
    let (launched, library, analyzer) = try await launchedAfterAnUpdateThatRaisedTheAnalysisVersion(
      afterAScanOf: Fixture.small.photos)
    await launched.open()
    try #require(!launched.showsNoSimilarPhotosFound)

    launched.leaveTheForeground()
    library.change(to: [])
    await launched.open()

    #expect(analyzer.calls == 0)
    #expect(launched.showsNoSimilarPhotosFound)
  }

  /// At launch, without Access, the model grouped nothing to group again on
  /// the return.
  @MainActor @Test
  func onItsReturnWithAccessGrantedInSettingsMeanwhileTheModelGroupsFromTheStoredAnalyses()
    async throws
  {
    let photos = Fixture.copiesFarApart.photos
    let (model, library) = try modelAndLibrary(
      of: photos, access: .denied, store: try await storeScanned(photos))
    await model.open()
    try #require(model.photoGroups.isEmpty)

    model.leaveTheForeground()
    library.changeAccess(to: .full)
    await model.open()

    #expect(model.photoGroups.map(\.id) == [copiesFarApart])
    #expect(model.libraryCheck == .upToDate)
  }

  @MainActor @Test func beforeTheFirstScanTheLastScansOutcomeIsNoneYet() async throws {
    let model = try model(of: Fixture.copiesFarApart.photos)

    await model.open()

    #expect(model.lastScanOutcome == .noneYet)
  }

  /// How a Scan of the small Fixture ends in a test.
  enum ScanEnding: CaseIterable {
    case complete
    case cancelledByTheUser
    /// The app left the foreground.
    case paused
    /// iOS ended the app while the Scan ran.
    case endedWithTheApp

    /// The Scan outcome the model keeps of a Scan that ended so.
    var scanOutcome: ScanOutcome {
      switch self {
      case .complete: .complete
      case .cancelledByTheUser: .cancelledByTheUser
      case .paused, .endedWithTheApp: .unfinished
      }
    }
  }

  /// Runs a Scan of the small Fixture on the store given until it ends as
  /// given, and once the store keeps what it shows, runs the body given with
  /// its model. A Scan that ended with the app is held meanwhile, as in the
  /// app it ran no further, so that it changes nothing in the store while
  /// the body reads it; it goes on only once the body has run, and is done
  /// before the test is.
  @MainActor
  private func afterAScan(
    endingAs ending: ScanEnding, on store: SwiftDataStore,
    _ body: (LibraryModel) async throws -> Void
  ) async throws {
    guard ending != .complete else {
      let model = try model(of: Fixture.small.photos, store: store)
      await model.scan()
      await model.waitUntilTheStoreKeepsWhatItShows()
      try await body(model)
      return
    }
    let (model, analyzer, scan) = try await scanCaught(
      after: 1, of: Fixture.small.photos, store: store)
    switch ending {
    case .cancelledByTheUser: model.cancel()
    case .paused: model.pause()
    case .complete, .endedWithTheApp: break
    }
    await model.waitUntilTheStoreKeepsWhatItShows()
    if ending != .endedWithTheApp {
      analyzer.letGo()
      await scan.value
    }
    try await body(model)
    analyzer.letGo()
    await scan.value
  }

  @MainActor @Test(.waitLimit, arguments: ScanEnding.allCases)
  func theLastScansOutcomeShowsAsItEnds(_ ending: ScanEnding) async throws {
    try await afterAScan(endingAs: ending, on: try SwiftDataStore()) { model in
      #expect(model.lastScanOutcome == ending.scanOutcome)
    }
  }

  /// The Scan outcome shows at launch before the model reads the library,
  /// where a Scan that ended unfinished resumes, which then ends as it does.
  @MainActor @Test(.waitLimit, arguments: ScanEnding.allCases)
  func theLastScansOutcomeIsKeptAcrossALaunch(_ ending: ScanEnding) async throws {
    let store = try SwiftDataStore()

    try await afterAScan(endingAs: ending, on: store) { _ in
      let library = HeldLibrary(InMemoryPhotoLibrary(Fixture.small.photos))
      let launched = LibraryModel(library: library, analyzer: StandInAnalyzer(), store: store)

      let opening = Task { await launched.open() }
      try #require(await eventually { library.isHolding })

      #expect(launched.lastScanOutcome == ending.scanOutcome)
      library.letGo()
      await opening.value
    }
  }

  // The start screen.

  @MainActor @Test
  func untilTheAppOpensItTheScreenShowsNeitherItsEmptyStateNorNoSimilarPhotosFoundButOffersAScan()
    throws
  {
    let model = try model(of: Fixture.small.photos)

    #expect(!model.showsEmptyState)
    #expect(!model.showsNoSimilarPhotosFound)
    #expect(model.canStartScan)
  }

  @MainActor @Test func beforeTheFirstScanTheScreenSaysWhatTheAppDoesAndOffersAScan() async throws {
    let model = try model(of: Fixture.small.photos)

    await model.open()

    #expect(model.showsEmptyState)
    #expect(!model.showsNoSimilarPhotosFound)
    #expect(model.canStartScan)
  }

  @MainActor @Test func aCompleteScanThatFoundNoPhotoGroupSaysNoSimilarPhotosFound() async throws {
    let model = try model(of: Fixture.small.photos)
    await model.open()

    await model.scan()

    #expect(model.photoGroups.isEmpty)
    #expect(model.showsNoSimilarPhotosFound)
    #expect(!model.showsEmptyState)
    #expect(model.canStartScan)
  }

  @MainActor @Test func aCompleteScanThatFoundAPhotoGroupDoesNotSayNoSimilarPhotosFound()
    async throws
  {
    let model = try model(of: Fixture.copiesFarApart.photos)
    await model.open()

    await model.scan()

    #expect(!model.showsNoSimilarPhotosFound)
  }

  @MainActor @Test(.waitLimit, arguments: [ScanEnding.cancelledByTheUser, .paused])
  func aScanThatEndedBeforeItWasCompleteWithoutAPhotoGroupDoesNotSayNoSimilarPhotosFound(
    _ ending: ScanEnding
  ) async throws {
    try await afterAScan(endingAs: ending, on: try SwiftDataStore()) { model in
      #expect(model.photoGroups.isEmpty)
      #expect(!model.showsNoSimilarPhotosFound)
      #expect(!model.showsEmptyState)
    }
  }

  @MainActor @Test(.waitLimit)
  func atLaunchAfterACompleteScanThatFoundNoneTheScreenSaysNoSimilarPhotosFoundOnlyOnceUpToDate()
    async throws
  {
    let photos = Fixture.small.photos
    let library = HeldLibrary(InMemoryPhotoLibrary(photos))
    let model = LibraryModel(
      library: library, analyzer: StandInAnalyzer(), store: try await storeScanned(photos))

    let opening = Task { await model.open() }
    try #require(await eventually { library.isHolding })

    #expect(model.lastScanOutcome == .complete)
    #expect(!model.showsNoSimilarPhotosFound)
    #expect(!model.showsEmptyState)
    // The User can start a Scan while the model checks (spec 0002, story 19).
    #expect(model.canStartScan)
    library.letGo()
    await opening.value
    #expect(model.showsNoSimilarPhotosFound)
    #expect(model.canStartScan)
  }

  /// As where the User reset the iPhone's privacy settings since a complete
  /// Scan, of a Fixture in which it found no Photo Group, or one: iOS asks
  /// for Access again, and the app has read nothing of the library under it,
  /// so the screen is the one before the first Scan.
  @MainActor @Test(arguments: [Fixture.small.name, Fixture.copiesFarApart.name])
  func atLaunchWithAccessNotYetAskedAfterACompleteScanTheScreenSaysWhatTheAppDoes(
    _ fixture: String
  ) async throws {
    let photos = try #require(Fixture.named(fixture)).photos
    let launched = try model(
      of: photos, access: .notYetAsked, store: try await storeScanned(photos))

    await launched.open()

    #expect(launched.lastScanOutcome == .complete)
    #expect(launched.photoGroups.isEmpty)
    #expect(launched.showsEmptyState)
    #expect(!launched.showsNoSimilarPhotosFound)
    #expect(launched.canStartScan)
  }

  /// A Scan that ended unfinished resumes at launch instead (`CheckTests`).
  @MainActor @Test(.waitLimit)
  func atLaunchAfterAScanTheUserCancelledBeforeItFoundAPhotoGroupTheScreenSaysWhatTheAppDoes()
    async throws
  {
    let store = try SwiftDataStore()

    try await afterAScan(endingAs: .cancelledByTheUser, on: store) { _ in
      let launched = try model(of: Fixture.small.photos, store: store)
      await launched.open()

      #expect(launched.showsEmptyState)
      #expect(!launched.showsNoSimilarPhotosFound)
    }
  }

  @MainActor @Test(.waitLimit) func whileAScanRunsTheScreenOffersNoOtherScan() async throws {
    let (model, analyzer, scan) = try await scanCaught(after: 1, of: Fixture.small.photos)

    #expect(!model.canStartScan)
    #expect(!model.showsNoSimilarPhotosFound)
    analyzer.letGo()
    await scan.value
  }
#endif
