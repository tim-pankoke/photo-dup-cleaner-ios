// The Library Model under test runs on the Stand-ins, which exist in debug
// builds only.
#if DEBUG
  import PhotoDupCleanerCore
  import Testing

  // What opening the app analyzes, at launch and on each return to the
  // foreground, after each Scan outcome (spec 0002, The Library Model): a
  // Check after a complete Scan, the Scan resumed after an unfinished one,
  // and nothing after a cancelled one or before the first.
  // The library's requests of thumbnails tell which Photos the analyzer was
  // asked to analyze, and its calls how many.

  /// The library after a complete Scan of the copies-far-apart Fixture, once
  /// the User saved a third copy of its second Photo and edited its third
  /// Photo: a Photo new to the library and a Photo edited since its
  /// Analysis.
  private let copiesFarApartWithANewAndAnEditedPhoto = Fixture.copiesFarApartWithAnotherCopy.photos
    .map { $0.photo.id == "copies-far-apart-3" ? $0.edited() : $0 }

  @MainActor @Test
  func atLaunchAfterACompleteScanACheckAnalyzesTheNewAndEditedPhotosAndThenGroups() async throws {
    let analyzer = WatchedAnalyzer()
    let (model, library) = try modelAndLibrary(
      of: copiesFarApartWithANewAndAnEditedPhoto, analyzer: analyzer,
      store: try await storeScanned(Fixture.copiesFarApart.photos))

    await model.open()

    #expect(analyzer.calls == 2)
    #expect(Set(library.thumbnailRequests) == ["copies-far-apart-copy-3", "copies-far-apart-3"])
    #expect(model.photoGroups.map(\.id) == [copiesFarApartWithAnotherCopy])
    #expect(model.libraryCheck == .upToDate)
  }

  @MainActor @Test
  func onItsReturnAfterACompleteScanACheckAnalyzesTheNewAndEditedPhotosAndThenGroups()
    async throws
  {
    let (model, library, analyzer, _) = try await scanned(Fixture.copiesFarApart.photos)
    let requestedByTheScan = library.thumbnailRequests.count

    model.leaveTheForeground()
    library.change(to: copiesFarApartWithANewAndAnEditedPhoto)
    await model.open()

    #expect(analyzer.calls == requestedByTheScan + 2)
    #expect(
      Set(library.thumbnailRequests.dropFirst(requestedByTheScan)) == [
        "copies-far-apart-copy-3", "copies-far-apart-3",
      ])
    #expect(model.photoGroups.map(\.id) == [copiesFarApartWithAnotherCopy])
    #expect(model.libraryCheck == .upToDate)
  }

  @MainActor @Test func atLaunchAfterACompleteScanAnUnchangedLibraryAnalyzesNothing() async throws {
    let photos = Fixture.copiesFarApart.photos
    let analyzer = WatchedAnalyzer()
    let (model, library) = try modelAndLibrary(
      of: photos, analyzer: analyzer, store: try await storeScanned(photos))

    await model.open()

    #expect(analyzer.calls == 0)
    #expect(library.thumbnailRequests.isEmpty)
    #expect(model.photoGroups.map(\.id) == [copiesFarApart])
    #expect(model.libraryCheck == .upToDate)
  }

  /// The library check leaves a Photo edited since its Analysis in its Photo
  /// Group, as it looked before, until the Check has analyzed it again: here
  /// cropped so heavily that it shows what no Photo of the Fixture shows.
  @MainActor @Test(.waitLimit)
  func aPhotoEditedMeanwhileShowsAsItLookedBeforeUntilTheCheckHasAnalyzedItAgain() async throws {
    let photos = Fixture.copiesFarApart.photos
    let cropped = "copies-far-apart-copy-1"
    let analyzer = WatchedAnalyzer(letThrough: 0)
    let model = try model(
      of: photos.map {
        $0.photo.id == cropped ? $0.edited().changed(image: GeneratedImage(seed: 101)) : $0
      }, analyzer: analyzer, store: try await storeScanned(photos))

    let opening = Task { await model.open() }
    try #require(await eventually { analyzer.calls == 1 })

    #expect(model.photoGroups.map(\.id) == [copiesFarApart])
    #expect(model.libraryCheck == .checking)
    analyzer.letGo()
    await opening.value
    #expect(model.photoGroups.map(\.id) == [copiesFarApartLessTheFirstCopy])
    #expect(model.libraryCheck == .upToDate)
  }

  /// The failing-and-icloud Fixture, of whose twelve Photos a Scan cannot
  /// analyze two: the first, which the analyzer cannot analyze, and the
  /// second, whose thumbnail comes neither from the iPhone nor from iCloud.
  private let failingAndICloud = Fixture.failingAndICloud.photos
  private let notAnalyzedByTheScan: Set<Photo.ID> = [
    "failing-and-icloud-1", "failing-and-icloud-2",
  ]

  /// Spec 0001, story 17: the next Scan tries them again, a Check does not.
  @MainActor @Test
  func atLaunchAfterACompleteScanACheckLeavesThePhotosThatScanCouldNotAnalyzeToTheNextScan()
    async throws
  {
    let analyzer = WatchedAnalyzer()
    let (launched, library) = try modelAndLibrary(
      of: failingAndICloud, analyzer: analyzer, store: try await storeScanned(failingAndICloud))

    await launched.open()

    #expect(analyzer.calls == 0)
    #expect(library.thumbnailRequests.isEmpty)
    #expect(launched.photosAnalyzed == 10)
    #expect(launched.photosNotAnalyzed == 2)
    #expect(launched.libraryCheck == .upToDate)
    await launched.scan()
    #expect(Set(library.thumbnailRequests) == notAnalyzedByTheScan)
  }

  /// The counts under the complete Scan stay as it left them: "10 of 12
  /// photos checked", and "2 photos could not be checked".
  @MainActor @Test
  func onItsReturnAfterACompleteScanACheckLeavesThePhotosThatScanCouldNotAnalyzeToTheNextScan()
    async throws
  {
    let (model, library, analyzer, _) = try await scanned(failingAndICloud)
    let (calls, requests) = (analyzer.calls, library.thumbnailRequests.count)

    model.leaveTheForeground()
    await model.open()

    #expect(analyzer.calls == calls)
    #expect(library.thumbnailRequests.count == requests)
    #expect(model.photosAnalyzed == 10)
    #expect(model.photosNotAnalyzed == 2)
    #expect(model.libraryCheck == .upToDate)
  }

  /// A Photo taken since a complete Scan of the copies-far-apart Fixture,
  /// which the analyzer cannot analyze.
  private let takenSinceAndUnanalyzable = GeneratedPhoto.distinct(
    1, idPrefix: "taken-since", firstSeed: 70
  ).map { $0.unanalyzable() }

  @MainActor @Test
  func aPhotoNewToTheLibraryThatTheCheckCouldNotAnalyzeIsLeftToTheNextScanToo() async throws {
    let (model, library, analyzer, _) = try await scanned(Fixture.copiesFarApart.photos)
    model.leaveTheForeground()
    library.change(to: Fixture.copiesFarApart.photos + takenSinceAndUnanalyzable)
    await model.open()
    let (calls, requests) = (analyzer.calls, library.thumbnailRequests.count)
    try #require(library.thumbnailRequests.last == "taken-since-1")
    try #require(model.photosNotAnalyzed == 1)

    model.leaveTheForeground()
    await model.open()

    #expect(analyzer.calls == calls)
    #expect(library.thumbnailRequests.count == requests)
    #expect(model.photosNotAnalyzed == 1)
  }

  /// The first Photo of the failing-and-icloud Fixture, which the analyzer
  /// cannot analyze, edited since the complete Scan: still unanalyzable, it
  /// counts as not analyzed again.
  @MainActor @Test
  func aCheckTriesAgainAPhotoThatCouldNotBeAnalyzedOnceItWasEditedSince() async throws {
    let analyzer = WatchedAnalyzer()
    let (launched, library) = try modelAndLibrary(
      of: failingAndICloud.map { $0.photo.id == "failing-and-icloud-1" ? $0.edited() : $0 },
      analyzer: analyzer, store: try await storeScanned(failingAndICloud))

    await launched.open()

    #expect(library.thumbnailRequests == ["failing-and-icloud-1"])
    #expect(analyzer.calls == 1)
    #expect(launched.photosNotAnalyzed == 2)
    launched.leaveTheForeground()
    await launched.open()
    #expect(analyzer.calls == 1)
  }

  /// As where iOS terminated the app after that Check: the store keeps the
  /// Photo it could not analyze, beside those the Scan left.
  @MainActor @Test
  func aPhotoNewToTheLibraryThatTheCheckCouldNotAnalyzeIsLeftToTheNextScanAfterTheNextLaunch()
    async throws
  {
    let store = try await storeScanned(Fixture.copiesFarApart.photos)
    let withIt = Fixture.copiesFarApart.photos + takenSinceAndUnanalyzable
    let checked = try model(of: withIt, store: store)
    await checked.open()
    try #require(checked.photosNotAnalyzed == 1)
    await checked.waitUntilTheStoreKeepsWhatItShows()
    let analyzer = WatchedAnalyzer()
    let (launched, library) = try modelAndLibrary(of: withIt, analyzer: analyzer, store: store)

    await launched.open()

    #expect(analyzer.calls == 0)
    #expect(library.thumbnailRequests.isEmpty)
    #expect(launched.photosNotAnalyzed == 1)
  }

  /// The User deleted the first Photo of the failing-and-icloud Fixture,
  /// which the analyzer cannot analyze, since the complete Scan.
  @MainActor @Test
  func aPhotoThatCouldNotBeAnalyzedCountsNoLongerOnceItIsGone() async throws {
    let analyzer = WatchedAnalyzer()
    let (launched, _) = try modelAndLibrary(
      of: failingAndICloud.filter { $0.photo.id != "failing-and-icloud-1" }, analyzer: analyzer,
      store: try await storeScanned(failingAndICloud))

    await launched.open()

    #expect(analyzer.calls == 0)
    #expect(launched.photosAnalyzed == 10)
    #expect(launched.photosNotAnalyzed == 1)
  }

  /// The Photos a complete Scan analyzed before a Check, and the three Photos
  /// the library gained since.
  private let analyzedBefore = GeneratedPhoto.distinct(4, idPrefix: "photo")
  private let added = GeneratedPhoto.distinct(3, idPrefix: "added", firstSeed: 11)

  /// A Check that a test caught mid-way, at launch after a complete Scan of
  /// `analyzedBefore`, of the library with the Photos `added` since: the
  /// model, its library, its analyzer, which holds back every analysis after
  /// the first until the Check stops or the test lets them go, its store,
  /// and the task of the opening.
  @MainActor
  private func checkCaught() async throws -> (
    model: LibraryModel, library: InMemoryPhotoLibrary, analyzer: WatchedAnalyzer,
    store: SwiftDataStore, opening: Task<Void, Never>
  ) {
    let store = try await storeScanned(analyzedBefore)
    let analyzer = WatchedAnalyzer(letThrough: 1)
    let (model, library) = try modelAndLibrary(
      of: analyzedBefore + added, analyzer: analyzer, store: store)
    let opening = Task { await model.open() }
    try #require(await eventually { analyzer.finished == 1 && analyzer.calls == added.count })
    return (model, library, analyzer, store, opening)
  }

  /// The Check of `checkCaught()`, once the app left the foreground, which
  /// paused it after it had analyzed one of the Photos `added`, and it has
  /// stopped: the model, its library, its analyzer, which holds back every
  /// later analysis until the test lets them go, its store, and the Photo
  /// the Check analyzed.
  @MainActor
  private func checkPaused() async throws -> (
    model: LibraryModel, library: InMemoryPhotoLibrary, analyzer: WatchedAnalyzer,
    store: SwiftDataStore, analyzedByTheCheck: Set<Photo.ID>
  ) {
    let (model, library, analyzer, store, opening) = try await checkCaught()
    model.leaveTheForeground()
    await opening.value
    await model.waitUntilTheLibraryCheckStops()
    let analyzedByTheCheck = Set(try await store.analyses().map(\.photoID)).subtracting(
      analyzedBefore.map(\.photo.id))
    try #require(analyzedByTheCheck.count == 1)
    return (model, library, analyzer, store, analyzedByTheCheck)
  }

  /// The User can start a Scan while the Check runs, which takes its place
  /// (spec 0002, story 19).
  @MainActor @Test(.waitLimit)
  func whileACheckRunsTheScreenSaysCheckingForChangesAndNeitherAScanRunsNorTheScreenStaysAwake()
    async throws
  {
    let (model, _, analyzer, _, opening) = try await checkCaught()

    #expect(model.libraryCheck == .checking)
    #expect(model.showsCheckingForChanges)
    #expect(model.scanState == .idle)
    #expect(model.progress == nil)
    #expect(!model.keepsScreenAwake)
    #expect(model.canStartScan)
    #expect(model.lastScanOutcome == .complete)
    analyzer.letGo()
    await opening.value
    #expect(model.libraryCheck == .upToDate)
    #expect(model.scanState == .idle)
    #expect(model.lastScanOutcome == .complete)
  }

  @MainActor @Test(.waitLimit)
  func aCheckPausedAsTheAppLeavesStopsAfterSavingWhatItAnalyzedAndTheNextOpeningContinuesIt()
    async throws
  {
    let (model, library, analyzer, store, analyzedByTheCheck) = try await checkPaused()

    #expect(model.libraryCheck == .checking)
    let requestedByTheCheck = library.thumbnailRequests.count
    analyzer.letGo()
    await model.open()
    #expect(
      Set(library.thumbnailRequests.dropFirst(requestedByTheCheck))
        == Set(added.map(\.photo.id)).subtracting(analyzedByTheCheck))
    #expect(analyzer.calls == added.count + 2)
    #expect(try await store.analyses().count == analyzedBefore.count + added.count)
    #expect(model.libraryCheck == .upToDate)
  }

  /// As where iOS terminated the app in the background after the Check
  /// paused.
  @MainActor @Test(.waitLimit)
  func aCheckPausedAsTheAppLeavesContinuesAtTheNextLaunch() async throws {
    let (_, _, _, store, analyzedByTheCheck) = try await checkPaused()
    let analyzer = WatchedAnalyzer()
    let (launched, library) = try modelAndLibrary(
      of: analyzedBefore + added, analyzer: analyzer, store: store)

    await launched.open()

    #expect(
      Set(library.thumbnailRequests) == Set(added.map(\.photo.id)).subtracting(analyzedByTheCheck))
    #expect(analyzer.calls == 2)
    #expect(launched.scanState == .idle)
    #expect(launched.lastScanOutcome == .complete)
    #expect(launched.libraryCheck == .upToDate)
  }

  /// The small Fixture's Photos, of which a Scan analyzed some before the
  /// app left the foreground, which paused it, and iOS terminated the app.
  @MainActor @Test(.waitLimit)
  func atLaunchAfterAnUnfinishedScanTheModelResumesItWithoutAnalyzingAgainWhatItAnalyzed()
    async throws
  {
    let photos = Fixture.small.photos
    let store = try SwiftDataStore()
    let (paused, pausedAnalyzer, scan) = try await scanCaught(after: 3, of: photos, store: store)
    paused.leaveTheForeground()
    pausedAnalyzer.letGo()
    await scan.value
    await paused.waitUntilTheStoreKeepsWhatItShows()
    let analyzedBefore = Set(try await store.analyses().map(\.photoID))
    try #require(analyzedBefore.count == 3)
    let analyzer = WatchedAnalyzer(letThrough: 0)
    let (launched, library) = try modelAndLibrary(of: photos, analyzer: analyzer, store: store)

    let opening = Task { await launched.open() }

    // It runs as the Scan it resumes, which keeps the screen awake.
    #expect(await eventually { analyzer.calls > 0 })
    #expect(launched.scanState == .running)
    #expect(launched.keepsScreenAwake)
    #expect(launched.photosAnalyzed == 3)
    analyzer.letGo()
    await opening.value
    #expect(launched.scanState == .complete)
    #expect(launched.lastScanOutcome == .complete)
    #expect(analyzer.calls == 9)
    #expect(Set(library.thumbnailRequests).isDisjoint(with: analyzedBefore))
    #expect(launched.photosAnalyzed == 12)
  }

  /// The series Fixture, of which a Scan analyzed the first seven Photos,
  /// the four shots of its series among them, before the app left the
  /// foreground, and iOS terminated the app; meanwhile the User deleted the
  /// second shot.
  @MainActor @Test(.waitLimit)
  func aScanResumedAtLaunchShowsThePhotoGroupsOfWhatWasAnalyzedLessThePhotosGoneWhileItRuns()
    async throws
  {
    let store = try SwiftDataStore()
    let (paused, _) = try modelAndLibrary(
      of: Fixture.series.photos, holdingAfter: 7, store: store)
    let scan = Task { await paused.scan() }
    try #require(await eventually { paused.photosAnalyzed == 7 })
    paused.leaveTheForeground()
    await scan.value
    await paused.waitUntilTheStoreKeepsWhatItShows()
    try #require(paused.photoGroups.map(\.id) == [seriesPhotoGroups[1]])
    let analyzer = WatchedAnalyzer(letThrough: 0)
    let launched = try model(
      of: Fixture.series.photos.filter { $0.photo.id != "series-shot-2" }, analyzer: analyzer,
      store: store)

    let opening = Task { await launched.open() }

    #expect(await eventually { analyzer.calls > 0 })
    #expect(
      launched.photoGroups.map(\.id) == [["series-shot-4", "series-shot-3", "series-shot-1"]])
    analyzer.letGo()
    await opening.value
    #expect(launched.photoGroups.count == 2)
  }

  /// The library holds back the thumbnail of the third copy, the last Photo
  /// of the nine, until its request is cancelled.
  @MainActor @Test(.waitLimit)
  func aScanStartedWhileACheckRunsTakesItsPlaceOnceItHasStopped() async throws {
    let analyzer = WatchedAnalyzer()
    let (model, library) = try modelAndLibrary(
      of: Fixture.copiesFarApartWithAnotherCopy.photos, holdingAfter: 8, analyzer: analyzer,
      store: try await storeScanned(Fixture.copiesFarApart.photos))
    let opening = Task { await model.open() }
    try #require(await eventually { library.thumbnailRequests == ["copies-far-apart-copy-3"] })

    await model.scan()
    await opening.value

    #expect(model.scanState == .complete)
    #expect(model.lastScanOutcome == .complete)
    #expect(model.libraryCheck == .upToDate)
    #expect(analyzer.calls == 1)
    #expect(model.photoGroups.map(\.id) == [copiesFarApartWithAnotherCopy])
  }

  /// The series Fixture less its second shot, which the User deleted, and
  /// with a Photo they took since.
  private let seriesChanged =
    Fixture.series.photos.filter { $0.photo.id != "series-shot-2" }
    + GeneratedPhoto.distinct(1, idPrefix: "taken-since", firstSeed: 70)

  /// The series Fixture's Photo Group of its shots, less the second.
  private let theShotsLessTheSecond = [["series-shot-4", "series-shot-3", "series-shot-1"]]

  /// A Scan of the series Fixture on the store given, which the User
  /// cancelled once it had analyzed its first seven Photos, the four shots of
  /// its series among them: its model, and its library, which a test
  /// changes.
  @MainActor
  private func scanOfTheSeriesCancelledAfterItsShots(on store: SwiftDataStore) async throws
    -> (model: LibraryModel, library: InMemoryPhotoLibrary, analyzer: WatchedAnalyzer)
  {
    let analyzer = WatchedAnalyzer()
    let (model, library) = try modelAndLibrary(
      of: Fixture.series.photos, holdingAfter: 7, analyzer: analyzer, store: store)
    let scan = Task { await model.scan() }
    try #require(await eventually { model.photosAnalyzed == 7 })
    model.cancel()
    await scan.value
    await model.waitUntilTheStoreKeepsWhatItShows()
    try #require(model.photoGroups.map(\.id) == [seriesPhotoGroups[1]])
    return (model, library, analyzer)
  }

  @MainActor @Test(.waitLimit)
  func atLaunchAfterACancelledScanNoPhotoIsAnalyzedUntilTheUserStartsOneButThePhotosGoneDrop()
    async throws
  {
    let store = try SwiftDataStore()
    _ = try await scanOfTheSeriesCancelledAfterItsShots(on: store)
    let analyzer = WatchedAnalyzer()
    let (launched, library) = try modelAndLibrary(
      of: seriesChanged, analyzer: analyzer, store: store)

    await launched.open()

    #expect(analyzer.calls == 0)
    #expect(library.thumbnailRequests.isEmpty)
    #expect(launched.photoGroups.map(\.id) == theShotsLessTheSecond)
    #expect(launched.libraryCheck == .upToDate)
    #expect(launched.lastScanOutcome == .cancelledByTheUser)
    #expect(launched.canStartScan)
    await launched.scan()
    #expect(Set(library.thumbnailRequests).contains("taken-since-1"))
    #expect(launched.lastScanOutcome == .complete)
  }

  @MainActor @Test(.waitLimit)
  func onItsReturnAfterACancelledScanNoPhotoIsAnalyzedButThePhotosGoneDrop() async throws {
    let (model, library, analyzer) = try await scanOfTheSeriesCancelledAfterItsShots(
      on: try SwiftDataStore())
    let (calls, requests) = (analyzer.calls, library.thumbnailRequests.count)

    model.leaveTheForeground()
    library.change(to: seriesChanged)
    await model.open()

    #expect(analyzer.calls == calls)
    #expect(library.thumbnailRequests.count == requests)
    #expect(model.photoGroups.map(\.id) == theShotsLessTheSecond)
    #expect(model.libraryCheck == .upToDate)
    #expect(model.scanState == .cancelled)
  }

  // Spec 0002, story 15: a Photo back in the library whose Analysis is up to
  // date, which the Photo Groups shown leave out, as where it was missing
  // from the library when the library check read it, joins its Photo Group
  // once a Scan, or a Check, that analyzes nothing has grouped the Photos;
  // without it, the screen would say "No similar photos found".

  /// The Photos of the copies-far-apart Fixture.
  private let copiesFarApartPhotos = Set(Fixture.copiesFarApart.photos.map(\.photo.id))

  /// The Photos of the copies-far-apart Fixture less the two copies of its
  /// second Photo, as where the User took the copies out of the Photos they
  /// selected for limited Access: its second Photo is left alone of its
  /// Photo Group, and so forms none.
  private let copiesFarApartLessItsCopies = copiesFarApartPhotos.subtracting([
    "copies-far-apart-copy-1", "copies-far-apart-copy-2",
  ])

  /// At the first launch after the update, on the store a version before
  /// this one left after a complete Scan of the copies-far-apart Fixture,
  /// whose Scan outcome is none yet, the library check reads the library
  /// without the copies, and opening the app analyzes nothing; the User
  /// selects them again while the app is away, and taps "Find Similar
  /// Photos" on its return.
  @MainActor @Test
  func aScanThatAnalyzesNothingGroupsThePhotosBackInTheLibraryFromTheirAnalyses() async throws {
    let analyzer = WatchedAnalyzer()
    let (model, library) = try modelAndLibrary(
      of: Fixture.copiesFarApart.photos, access: .limited, analyzer: analyzer,
      store: try await storeOfAnEarlierVersion(scanning: Fixture.copiesFarApart.photos))
    library.select(copiesFarApartLessItsCopies)
    await model.open()
    try #require(model.photoGroups.isEmpty)
    model.leaveTheForeground()
    library.select(copiesFarApartPhotos)
    await model.open()

    await model.scan()

    #expect(analyzer.calls == 0)
    #expect(model.scanState == .complete)
    #expect(model.photoGroups.map(\.id) == [copiesFarApart])
    #expect(!model.showsNoSimilarPhotosFound)
  }

  /// After a complete Scan of the copies-far-apart Fixture, the app launches
  /// with the copies out of the library, and leaves the foreground while the
  /// library check reads the stored Analyses, before any Check could delete
  /// those of the copies; the User selects them again while it is away.
  @MainActor @Test(.waitLimit)
  func aCheckThatAnalyzesNothingGroupsThePhotosBackInTheLibraryFromTheirAnalyses() async throws {
    let store = StoreHeldAfterItsFirstReading(
      try await storeScanned(Fixture.copiesFarApart.photos))
    let analyzer = WatchedAnalyzer()
    let (model, library) = try modelAndLibrary(
      of: Fixture.copiesFarApart.photos, access: .limited, analyzer: analyzer, store: store)
    library.select(copiesFarApartLessItsCopies)
    let launch = Task { await model.open() }
    try #require(await eventually { store.isHolding })
    model.leaveTheForeground()
    store.letGo()
    await launch.value
    try #require(model.photoGroups.isEmpty)
    library.select(copiesFarApartPhotos)

    await model.open()

    #expect(analyzer.calls == 0)
    #expect(model.photoGroups.map(\.id) == [copiesFarApart])
    #expect(model.libraryCheck == .upToDate)
    #expect(!model.showsNoSimilarPhotosFound)
  }

  @MainActor @Test func beforeTheFirstScanOpeningTheAppAnalyzesNothing() async throws {
    let analyzer = WatchedAnalyzer()
    let (model, library) = try modelAndLibrary(of: Fixture.series.photos, analyzer: analyzer)

    await model.open()

    #expect(analyzer.calls == 0)
    #expect(library.thumbnailRequests.isEmpty)
    #expect(model.libraryCheck == .upToDate)
  }

  /// A store that a version before this one left after a complete Scan of
  /// the series Fixture keeps no Scan outcome, which counts as none yet.
  @MainActor @Test
  func atTheFirstLaunchAfterTheUpdateOpeningTheAppAnalyzesNoPhotoNewToTheLibrary() async throws {
    let store = try await storeOfAnEarlierVersion(scanning: Fixture.series.photos)
    let analyzer = WatchedAnalyzer()
    let (model, library) = try modelAndLibrary(
      of: seriesChanged, analyzer: analyzer, store: store)

    await model.open()

    #expect(analyzer.calls == 0)
    #expect(library.thumbnailRequests.isEmpty)
    #expect(model.lastScanOutcome == .noneYet)
    #expect(model.photoGroups.map(\.id) == [seriesPhotoGroups[0]] + theShotsLessTheSecond)
  }
#endif
