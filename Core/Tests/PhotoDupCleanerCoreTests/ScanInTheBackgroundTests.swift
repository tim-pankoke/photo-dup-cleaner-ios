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
    let continuedTasks = StandInContinuedTaskScheduler(answer: .runs)
    let (model, analyzer, scan) = try await scanCaught(
      after: 5, of: GeneratedPhoto.distinct(12, idPrefix: "photo"),
      continuedTasks: continuedTasks)
    let task = try #require(continuedTasks.tasks.first)

    model.leaveTheForeground()

    #expect(model.scanState == .running)
    analyzer.letGo()
    await scan.value
    #expect(model.scanState == .complete)
    #expect(model.photosAnalyzed == 12)
    #expect(model.lastScanOutcome == .complete)
    #expect(await eventually { !task.endings.isEmpty })
    #expect(task.endings == [.complete])
    #expect(continuedTasks.submissions == 1)
  }

  @MainActor @Test(.waitLimit)
  func aScanThatGoesOnWhileTheAppIsAwayKeepsGoingAsItReturnsAndLeavesAgain() async throws {
    let continuedTasks = StandInContinuedTaskScheduler(answer: .runs)
    let (model, analyzer, scan) = try await scanCaught(
      after: 5, of: GeneratedPhoto.distinct(12, idPrefix: "photo"),
      continuedTasks: continuedTasks)
    let task = try #require(continuedTasks.tasks.first)
    model.leaveTheForeground()

    await model.open()
    #expect(model.scanState == .running)
    model.leaveTheForeground()

    #expect(model.scanState == .running)
    analyzer.letGo()
    await scan.value
    #expect(model.scanState == .complete)
    #expect(model.photosAnalyzed == 12)
    #expect(await eventually { !task.endings.isEmpty })
    #expect(task.endings == [.complete])
    #expect(continuedTasks.submissions == 1)
  }

  /// The Scan continues where a complete one of the first five Photos
  /// stopped, and the last Photo fails: each counts as done, as the screen's
  /// bar counts them.
  @MainActor @Test(.waitLimit)
  func theContinuedTaskShowsThePhotosTheScanIsDoneWithOfTheLibrarysAsEachIsDone() async throws {
    let photos = GeneratedPhoto.distinct(12, idPrefix: "photo")
    let store = try await storeScanned(Array(photos.prefix(5)))
    let continuedTasks = StandInContinuedTaskScheduler(answer: .runs)
    let library = InMemoryPhotoLibrary(
      photos.map { $0.photo.id == "photo-12" ? $0.unanalyzable() : $0 })
    let (model, analyzer, scan) = try await scanCaught(
      after: 0, in: library, store: store, continuedTasks: continuedTasks)
    // The analyzer holds back every analysis until the Scan has read the
    // library and its task runs.
    try #require(await eventually { model.progress != nil && !continuedTasks.tasks.isEmpty })

    analyzer.letGo()
    await scan.value

    #expect(model.photosAnalyzed == 11)
    #expect(model.photosNotAnalyzed == 1)
    #expect(
      continuedTasks.tasks.first?.shown == (5...12).map { ScanProgress(photosDone: $0, of: 12) })
  }

  @MainActor @Test(.waitLimit)
  func aScanWhoseContinuedTaskIOSRefusesRunsWhileTheAppIsOpenAndPausesWhenItLeaves() async throws {
    let store = try SwiftDataStore()
    let continuedTasks = StandInContinuedTaskScheduler(answer: .refuses)
    let (model, analyzer, scan) = try await scanCaught(
      after: 5, of: GeneratedPhoto.distinct(12, idPrefix: "photo"), store: store,
      continuedTasks: continuedTasks)
    try #require(await eventually { continuedTasks.submissions == 1 })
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
    #expect(continuedTasks.submissions == 1)
  }

  @MainActor @Test(.waitLimit)
  func whereIOSEndsTheContinuedTaskWhileTheAppIsAwayTheScanPausesAfterSavingAndResumesAsItOpens()
    async throws
  {
    let store = try SwiftDataStore()
    let continuedTasks = StandInContinuedTaskScheduler(answer: .runs)
    let (model, analyzer, scan) = try await scanCaught(
      after: 5, of: GeneratedPhoto.distinct(12, idPrefix: "photo"), store: store,
      continuedTasks: continuedTasks)
    let task = try #require(continuedTasks.tasks.first)
    model.leaveTheForeground()

    task.endAsIOSDoes()

    try #require(await eventually { model.scanState == .paused })
    await scan.value
    #expect(model.lastScanOutcome == .unfinished)
    #expect(await eventually { !task.endings.isEmpty })
    #expect(task.endings == [.incomplete])
    // Saved before the app ended the task, after which iOS may suspend it.
    #expect(try await store.analyses().count == 5)
    #expect(try await store.scanOutcome() == .unfinished)
    analyzer.letGo()
    await model.open()
    #expect(model.scanState == .complete)
    #expect(model.photosAnalyzed == 12)
    // The resumed Scan has no task of its own.
    #expect(continuedTasks.submissions == 1)
  }

  @MainActor @Test(.waitLimit)
  func whereIOSEndsTheContinuedTaskWhileTheAppIsOpenTheScanGoesOnAndPausesOnceTheAppLeaves()
    async throws
  {
    let store = try SwiftDataStore()
    let continuedTasks = StandInContinuedTaskScheduler(answer: .runs)
    let (model, analyzer, scan) = try await scanCaught(
      after: 5, of: GeneratedPhoto.distinct(12, idPrefix: "photo"), store: store,
      continuedTasks: continuedTasks)
    let task = try #require(continuedTasks.tasks.first)

    task.endAsIOSDoes()

    #expect(model.scanState == .running)
    model.leaveTheForeground()
    try #require(await eventually { model.scanState == .paused })
    await scan.value
    #expect(model.lastScanOutcome == .unfinished)
    #expect(try await store.analyses().count == 5)
    #expect(await eventually { !task.endings.isEmpty })
    #expect(task.endings == [.incomplete])
    analyzer.letGo()
  }

  @MainActor @Test(.waitLimit)
  func cancellingAScanInTheAppEndsItsContinuedTaskAndCountsAsCancelledByTheUser() async throws {
    let store = try SwiftDataStore()
    let continuedTasks = StandInContinuedTaskScheduler(answer: .runs)
    let (model, analyzer, scan) = try await scanCaught(
      after: 5, of: GeneratedPhoto.distinct(12, idPrefix: "photo"), store: store,
      continuedTasks: continuedTasks)
    let task = try #require(continuedTasks.tasks.first)

    model.cancel()
    await scan.value

    #expect(model.scanState == .cancelled)
    #expect(model.lastScanOutcome == .cancelledByTheUser)
    #expect(await eventually { !task.endings.isEmpty })
    #expect(task.endings == [.incomplete])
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
    let continuedTasks = StandInContinuedTaskScheduler(answer: .runs)
    let analyzer = WatchedAnalyzer(letThrough: 2)
    let model = LibraryModel(
      library: InMemoryPhotoLibrary(photos), analyzer: analyzer, store: store,
      continuedTasks: continuedTasks)

    let opening = Task { await model.open() }
    try #require(await eventually { model.photosAnalyzed == 7 })

    #expect(model.scanState == .running)
    model.leaveTheForeground()
    try #require(await eventually { model.scanState == .paused })
    await opening.value
    #expect(continuedTasks.submissions == 0)
    analyzer.letGo()
  }

  @MainActor @Test(.waitLimit)
  func aCheckSubmitsNoContinuedTask() async throws {
    let photos = GeneratedPhoto.distinct(6, idPrefix: "photo")
    let continuedTasks = StandInContinuedTaskScheduler(answer: .runs)
    let analyzer = WatchedAnalyzer()
    let model = LibraryModel(
      library: InMemoryPhotoLibrary(photos), analyzer: analyzer,
      store: try await storeScanned(Array(photos.prefix(4))), continuedTasks: continuedTasks)

    await model.open()

    // The Check analyzed the two Photos new to the library.
    #expect(analyzer.calls == 2)
    #expect(model.libraryCheck == .upToDate)
    #expect(continuedTasks.submissions == 0)
  }

  @MainActor @Test(.waitLimit)
  func whereTheAppLeavesBeforeIOSRunsTheContinuedTaskTheScanPausesAndTheTaskEndsOnceItRuns()
    async throws
  {
    let continuedTasks = StandInContinuedTaskScheduler(answer: .waits)
    let (model, analyzer, scan) = try await scanCaught(
      after: 5, of: GeneratedPhoto.distinct(12, idPrefix: "photo"), continuedTasks: continuedTasks)
    try #require(await eventually { continuedTasks.submissions == 1 })
    model.leaveTheForeground()
    try #require(await eventually { model.scanState == .paused })
    await scan.value

    continuedTasks.runTheWaitingTasks()

    let task = try #require(continuedTasks.tasks.first)
    #expect(await eventually { !task.endings.isEmpty })
    #expect(task.endings == [.incomplete])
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
    let continuedTasks = StandInContinuedTaskScheduler(answer: .waits)
    let (model, analyzer, scan) = try await scanCaught(
      after: 5, of: GeneratedPhoto.distinct(12, idPrefix: "photo"), continuedTasks: continuedTasks)
    try #require(await eventually { continuedTasks.submissions == 1 })
    continuedTasks.runTheWaitingTasks()
    let task = try #require(continuedTasks.tasks.first)

    task.endAsIOSDoes()
    // Gives the model the main actor, where it learns that the task runs.
    try await Task.sleep(for: .milliseconds(50))
    model.leaveTheForeground()

    try #require(await eventually { model.scanState == .paused })
    await scan.value
    #expect(await eventually { !task.endings.isEmpty })
    #expect(task.endings == [.incomplete])
    analyzer.letGo()
  }
#endif
