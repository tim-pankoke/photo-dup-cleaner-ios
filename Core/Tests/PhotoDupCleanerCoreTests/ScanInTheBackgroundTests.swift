// The Library Model under test runs on the Stand-ins, which exist in debug
// builds only.
#if DEBUG
  import PhotoDupCleanerCore
  import Testing

  // A Scan the User started with a tap goes on once they leave the app, in
  // its continued task, where iOS runs one (spec 0002, The Scan in the
  // background): the Stand-in for iOS's scheduler runs it, refuses it, or
  // ends it as iOS does. `leaveTheForeground()` is the app leaving the
  // foreground, and `open()` its return.

  @MainActor @Test(.waitLimit)
  func aTappedScanWhoseContinuedTaskIOSRunsGoesOnWhenTheAppLeavesAndEndsItOnceComplete()
    async throws
  {
    let (model, analyzer, scan, scheduler, task) = try await scanCaughtInItsContinuedTask()

    model.leaveTheForeground()

    #expect(model.scanState == .running)
    analyzer.letGo()
    await scan.value
    #expect(model.scanState == .complete)
    #expect(model.photosAnalyzed == 12)
    #expect(model.lastScanOutcome == .complete)
    #expect(await endings(of: task) == [.complete])
    #expect(scheduler.submissions == 1)
  }

  /// Of a library unchanged meanwhile: the return reads it again in the
  /// Scan, as the library check, which is checking until then.
  @MainActor @Test(.waitLimit)
  func aScanThatGoesOnWhileTheAppIsAwayKeepsGoingAsItReturnsAndLeavesAgain() async throws {
    let scheduler = StandInContinuedTaskScheduler(answer: .runs)
    // The Scan reads the library at once, and again on the return once the
    // test lets it.
    let library = HeldLibrary(
      InMemoryPhotoLibrary(GeneratedPhoto.distinct(12, idPrefix: "photo")), letThrough: 1)
    let (model, analyzer, scan) = try await scanCaught(
      after: 5, in: library, continuedTaskScheduler: scheduler)
    let task = try #require(scheduler.tasks.first)
    model.leaveTheForeground()

    let returning = Task { await model.open() }
    try #require(await eventually { library.isHolding })
    #expect(model.libraryCheck == .checking)
    #expect(model.scanState == .running)
    // The count the screen shows, until the Scan has read the library.
    #expect(model.photosDone == 5)
    #expect(model.progress == 5.0 / 12)
    library.letGo()
    try #require(await eventually { model.libraryCheck == .upToDate })
    model.leaveTheForeground()

    #expect(model.scanState == .running)
    analyzer.letGo()
    await returning.value
    await scan.value
    #expect(model.scanState == .complete)
    #expect(model.photosAnalyzed == 12)
    #expect(model.photosNotAnalyzed == 0)
    #expect(await endings(of: task) == [.complete])
    #expect(scheduler.submissions == 1)
  }

  /// As where the User tapped Scan before the launch opened the model, and
  /// never left the app: the Scan read the library itself, and the opening
  /// reads it no more.
  @MainActor @Test(.waitLimit)
  func theOpeningAtLaunchLeavesATappedScanThatRunsAsItIs() async throws {
    let scheduler = StandInContinuedTaskScheduler(answer: .runs)
    // The Scan reads the library at once, and any later reading waits.
    let library = HeldLibrary(
      InMemoryPhotoLibrary(GeneratedPhoto.distinct(12, idPrefix: "photo")), letThrough: 1)
    let (model, analyzer, scan) = try await scanCaught(
      after: 5, in: library, continuedTaskScheduler: scheduler)

    await model.open()

    #expect(!library.isHolding)
    #expect(model.libraryCheck == .upToDate)
    #expect(model.scanState == .running)
    analyzer.letGo()
    await scan.value
    #expect(model.photosAnalyzed == 12)
  }

  /// As where the User turned the app's Access off in Settings while the
  /// Scan went on: it pauses, after saving what it analyzed, as a paused
  /// Scan stays paused on such a return, and reads nothing, so that it
  /// forgets no Analysis; a later return that finds the Access back resumes
  /// it.
  @MainActor @Test(.waitLimit)
  func aScanThatGoesOnWhileTheAppIsAwayPausesOnAReturnUnderAccessThatLetsItReadNothing()
    async throws
  {
    let store = try SwiftDataStore()
    let scheduler = StandInContinuedTaskScheduler(answer: .runs)
    let library = InMemoryPhotoLibrary(GeneratedPhoto.distinct(12, idPrefix: "photo"))
    let (model, analyzer, scan) = try await scanCaught(
      after: 5, in: library, store: store, continuedTaskScheduler: scheduler)
    let task = try #require(scheduler.tasks.first)
    model.leaveTheForeground()
    library.changeAccess(to: .denied)

    await model.open()

    await scan.value
    #expect(model.scanState == .paused)
    #expect(model.lastScanOutcome == .unfinished)
    #expect(try await store.analyses().count == 5)
    #expect(await endings(of: task) == [.incomplete])
    analyzer.letGo()
    model.leaveTheForeground()
    library.changeAccess(to: .full)
    await model.open()
    #expect(model.scanState == .complete)
    #expect(model.photosAnalyzed == 12)
  }

  @MainActor @Test(.waitLimit)
  func cancellingAScanWhileItReadsTheLibraryAgainOnTheReturnEndsItsContinuedTask() async throws {
    let store = try SwiftDataStore()
    let scheduler = StandInContinuedTaskScheduler(answer: .runs)
    let library = HeldLibrary(
      InMemoryPhotoLibrary(GeneratedPhoto.distinct(12, idPrefix: "photo")), letThrough: 1)
    let (model, analyzer, scan) = try await scanCaught(
      after: 5, in: library, store: store, continuedTaskScheduler: scheduler)
    let task = try #require(scheduler.tasks.first)
    model.leaveTheForeground()
    let returning = Task { await model.open() }
    try #require(await eventually { library.isHolding })

    model.cancel()
    await returning.value
    await scan.value

    #expect(model.scanState == .cancelled)
    #expect(model.lastScanOutcome == .cancelledByTheUser)
    #expect(await endings(of: task) == [.incomplete])
    #expect(try await store.analyses().count == 5)
    analyzer.letGo()
  }

  /// While the Scan went on, the User deleted in Photos a copy in the Photo
  /// Group that shows and a Photo the Scan had yet to reach: the app's return
  /// reads the library again, as each opening does (spec 0002, The Library
  /// Model), and drops them from the Photo Groups while the Scan still runs.
  /// The Scan goes on with the library as it is, and counts neither as a
  /// Photo that could not be checked, nor in its progress.
  @MainActor @Test(.waitLimit)
  func aScanThatGoesOnWhileTheAppIsAwayDropsThePhotosGoneMeanwhileOnItsReturn() async throws {
    let scanned = Fixture.copiesFarApart.photos
    let added = GeneratedPhoto.distinct(6, idPrefix: "added", firstSeed: 11)
    let library = InMemoryPhotoLibrary(scanned)
    let scheduler = StandInContinuedTaskScheduler(answer: .runs)
    // Of the Photos added, it lets one through, and holds back the four that
    // the Scan analyzes next, so that it has yet to reach the sixth.
    let analyzer = WatchedAnalyzer(letThrough: 1)
    let model = LibraryModel(
      library: library, analyzer: analyzer, store: try await storeScanned(scanned),
      continuedTaskScheduler: scheduler)
    await model.open()
    library.change(to: scanned + added)
    let scan = Task { await model.scan() }
    try #require(await eventually { model.photosAnalyzed == 9 && !scheduler.tasks.isEmpty })
    let task = try #require(scheduler.tasks.first)
    model.leaveTheForeground()
    let gone: Set<Photo.ID> = ["copies-far-apart-copy-1", "added-6"]
    library.change(to: (scanned + added).filter { !gone.contains($0.photo.id) })

    let returning = Task { await model.open() }

    try #require(await eventually { model.photosInLibrary == 12 })
    #expect(model.photoGroups.map(\.id) == [copiesFarApartLessTheFirstCopy])
    #expect(model.scanState == .running)
    analyzer.letGo()
    await returning.value
    await scan.value
    #expect(model.scanState == .complete)
    #expect(model.photoGroups.map(\.id) == [copiesFarApartLessTheFirstCopy])
    #expect(model.photosAnalyzed == 12)
    #expect(model.photosNotAnalyzed == 0)
    #expect(task.shown.last == ScanProgress(photosDone: 12, of: 12))
    #expect(await endings(of: task) == [.complete])
    #expect(scheduler.submissions == 1)
  }

  /// The User cancels the Scan on the app's return while its run still waits
  /// for the analyses under way, before it reads the library again: the
  /// library check reads it, as after any Scan they cancelled, so that the
  /// Photo Groups drop the Photo that is gone, and the screen says
  /// "Checking for changes…" no more.
  @MainActor @Test(.waitLimit)
  func aScanCancelledOnTheReturnBeforeItReadsTheLibraryAgainLeavesTheLibraryCheckToReadIt()
    async throws
  {
    let scanned = Fixture.copiesFarApart.photos
    let added = GeneratedPhoto.distinct(6, idPrefix: "added", firstSeed: 11)
    let library = InMemoryPhotoLibrary(scanned)
    let scheduler = StandInContinuedTaskScheduler(answer: .runs)
    let analyzer = WatchedAnalyzer(letThrough: 1, holdingThroughAStop: true)
    let model = LibraryModel(
      library: library, analyzer: analyzer, store: try await storeScanned(scanned),
      continuedTaskScheduler: scheduler)
    await model.open()
    library.change(to: scanned + added)
    let scan = Task { await model.scan() }
    try #require(await eventually { model.photosAnalyzed == 9 && !scheduler.tasks.isEmpty })
    model.leaveTheForeground()
    library.change(to: (scanned + added).filter { $0.photo.id != "copies-far-apart-copy-1" })
    let returning = Task { await model.open() }
    try #require(await eventually { model.libraryCheck == .checking })

    model.cancel()
    analyzer.letGo()
    await returning.value
    await scan.value

    #expect(model.scanState == .cancelled)
    #expect(model.libraryCheck == .upToDate)
    #expect(!model.showsCheckingForChanges)
    #expect(model.photoGroups.map(\.id) == [copiesFarApartLessTheFirstCopy])
  }

  /// The Scan continues where a complete one of the first five Photos
  /// stopped, and the last Photo fails: each counts as done, as the screen's
  /// bar counts them.
  @MainActor @Test(.waitLimit)
  func theContinuedTaskShowsThePhotosTheScanIsDoneWithOfTheLibrarysAsEachIsDone() async throws {
    let photos = GeneratedPhoto.distinct(12, idPrefix: "photo")
    let store = try await storeScanned(Array(photos.prefix(5)))
    let scheduler = StandInContinuedTaskScheduler(answer: .runs)
    let library = InMemoryPhotoLibrary(
      photos.map { $0.photo.id == "photo-12" ? $0.unanalyzable() : $0 })
    let (model, analyzer, scan) = try await scanCaught(
      after: 0, in: library, store: store, continuedTaskScheduler: scheduler)
    // The analyzer holds back every analysis until the Scan has read the
    // library and its task runs.
    try #require(await eventually { model.progress != nil && !scheduler.tasks.isEmpty })

    analyzer.letGo()
    await scan.value

    #expect(model.photosAnalyzed == 11)
    #expect(model.photosNotAnalyzed == 1)
    #expect(
      scheduler.tasks.first?.shown == (5...12).map { ScanProgress(photosDone: $0, of: 12) })
  }

  @MainActor @Test(.waitLimit)
  func aScanWhoseContinuedTaskIOSRefusesRunsWhileTheAppIsOpenAndPausesWhenItLeaves() async throws {
    let store = try SwiftDataStore()
    let scheduler = StandInContinuedTaskScheduler(answer: .refuses)
    let (model, analyzer, scan) = try await scanCaught(
      after: 5, of: GeneratedPhoto.distinct(12, idPrefix: "photo"), store: store,
      continuedTaskScheduler: scheduler)
    try #require(await eventually { scheduler.submissions == 1 })
    #expect(model.scanState == .running)

    model.leaveTheForeground()
    await scan.value

    #expect(model.scanState == .paused)
    #expect(model.lastScanOutcome == .unfinished)
    #expect(try await store.analyses().count == 5)
    analyzer.letGo()
    await model.open()
    #expect(model.scanState == .complete)
    #expect(model.photosAnalyzed == 12)
    // The resumed Scan has no task of its own.
    #expect(scheduler.submissions == 1)
  }

  @MainActor @Test(.waitLimit)
  func whereIOSEndsTheContinuedTaskWhileTheAppIsAwayTheScanPausesAfterSavingAndResumesAsItOpens()
    async throws
  {
    let store = try SwiftDataStore()
    let (model, analyzer, scan, scheduler, task) = try await scanCaughtInItsContinuedTask(
      store: store)
    model.leaveTheForeground()

    task.endAsIOSDoes()

    try #require(await eventually { model.scanState == .paused })
    await scan.value
    #expect(model.lastScanOutcome == .unfinished)
    #expect(await endings(of: task) == [.incomplete])
    // Saved before the app ended the task, after which iOS may suspend it.
    #expect(try await store.analyses().count == 5)
    #expect(try await store.scanOutcome() == .unfinished)
    analyzer.letGo()
    await model.open()
    #expect(model.scanState == .complete)
    #expect(model.photosAnalyzed == 12)
    // The resumed Scan has no task of its own.
    #expect(scheduler.submissions == 1)
  }

  @MainActor @Test(.waitLimit)
  func whereIOSEndsTheContinuedTaskWhileTheAppIsOpenTheScanGoesOnAndPausesOnceTheAppLeaves()
    async throws
  {
    let store = try SwiftDataStore()
    let (model, analyzer, scan, _, task) = try await scanCaughtInItsContinuedTask(
      store: store)

    task.endAsIOSDoes()

    #expect(model.scanState == .running)
    model.leaveTheForeground()
    try #require(await eventually { model.scanState == .paused })
    await scan.value
    #expect(model.lastScanOutcome == .unfinished)
    #expect(try await store.analyses().count == 5)
    #expect(await endings(of: task) == [.incomplete])
    analyzer.letGo()
  }

  @MainActor @Test(.waitLimit)
  func cancellingAScanInTheAppEndsItsContinuedTaskAndCountsAsCancelledByTheUser() async throws {
    let store = try SwiftDataStore()
    let (model, analyzer, scan, _, task) = try await scanCaughtInItsContinuedTask(
      store: store)

    model.cancel()
    await scan.value

    #expect(model.scanState == .cancelled)
    #expect(model.lastScanOutcome == .cancelledByTheUser)
    #expect(await endings(of: task) == [.incomplete])
    #expect(try await store.scanOutcome() == .cancelledByTheUser)
    #expect(try await store.analyses().count == 5)
    analyzer.letGo()
  }

  /// No tap started the Scan that the launch resumes, after one that paused
  /// before iOS terminated the app.
  @MainActor @Test(.waitLimit)
  func aScanResumedAsTheAppLaunchesSubmitsNoContinuedTaskAndPausesWhenTheAppLeaves()
    async throws
  {
    let photos = GeneratedPhoto.distinct(12, idPrefix: "photo")
    let store = try SwiftDataStore()
    let (paused, analyzedBefore, stopped) = try await scanCaught(
      after: 5, of: photos, store: store)
    paused.leaveTheForeground()
    await stopped.value
    await paused.waitUntilTheStoreKeepsWhatItShows()
    analyzedBefore.letGo()
    let scheduler = StandInContinuedTaskScheduler(answer: .runs)
    let analyzer = WatchedAnalyzer(letThrough: 2)
    let model = LibraryModel(
      library: InMemoryPhotoLibrary(photos), analyzer: analyzer, store: store,
      continuedTaskScheduler: scheduler)

    let opening = Task { await model.open() }
    try #require(await eventually { model.photosAnalyzed == 7 })

    #expect(model.scanState == .running)
    model.leaveTheForeground()
    try #require(await eventually { model.scanState == .paused })
    await opening.value
    #expect(scheduler.submissions == 0)
    analyzer.letGo()
  }

  @MainActor @Test(.waitLimit)
  func aCheckSubmitsNoContinuedTask() async throws {
    let photos = GeneratedPhoto.distinct(6, idPrefix: "photo")
    let scheduler = StandInContinuedTaskScheduler(answer: .runs)
    let analyzer = WatchedAnalyzer()
    let model = LibraryModel(
      library: InMemoryPhotoLibrary(photos), analyzer: analyzer,
      store: try await storeScanned(Array(photos.prefix(4))), continuedTaskScheduler: scheduler)

    await model.open()

    // The Check analyzed the two Photos new to the library.
    #expect(analyzer.calls == 2)
    #expect(model.libraryCheck == .upToDate)
    #expect(scheduler.submissions == 0)
  }

  @MainActor @Test(.waitLimit)
  func whereTheAppLeavesBeforeIOSRunsTheContinuedTaskTheScanPausesAndTheTaskEndsOnceItRuns()
    async throws
  {
    let scheduler = StandInContinuedTaskScheduler(answer: .waits)
    let (model, analyzer, scan) = try await scanCaught(
      after: 5, of: GeneratedPhoto.distinct(12, idPrefix: "photo"),
      continuedTaskScheduler: scheduler)
    try #require(await eventually { scheduler.submissions == 1 })
    model.leaveTheForeground()
    try #require(await eventually { model.scanState == .paused })
    await scan.value

    scheduler.runTheWaitingTasks()

    let task = try #require(scheduler.tasks.first)
    #expect(await endings(of: task) == [.incomplete])
    #expect(task.shown.isEmpty)
    #expect(model.scanState == .paused)
    analyzer.letGo()
  }

  /// In the app, iOS tells of its end and of the task that runs each on the
  /// main actor, where the model may learn of the end first.
  @MainActor @Test(.waitLimit)
  func aContinuedTaskThatIOSEndsBeforeTheModelLearnsThatItRunsLeavesTheScanToPauseAsTheAppLeaves()
    async throws
  {
    let scheduler = StandInContinuedTaskScheduler(answer: .waits)
    let (model, analyzer, scan) = try await scanCaught(
      after: 5, of: GeneratedPhoto.distinct(12, idPrefix: "photo"),
      continuedTaskScheduler: scheduler)
    try #require(await eventually { scheduler.submissions == 1 })
    scheduler.runTheWaitingTasks()
    let task = try #require(scheduler.tasks.first)

    task.endAsIOSDoes()
    // Gives the model the main actor, where it learns that the task runs.
    try await Task.sleep(for: .milliseconds(50))
    model.leaveTheForeground()

    try #require(await eventually { model.scanState == .paused })
    await scan.value
    #expect(await endings(of: task) == [.incomplete])
    analyzer.letGo()
  }
#endif
