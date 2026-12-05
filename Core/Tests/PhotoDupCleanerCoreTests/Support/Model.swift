#if DEBUG
  import PhotoDupCleanerCore
  import Testing

  /// A Library Model of the in-memory library of the Photos given, unpaced
  /// and with the Access given, with the analyzer given and the store given
  /// or a new one in memory.
  @MainActor
  func model(
    of photos: [GeneratedPhoto], access: LibraryAccess = .full,
    analyzer: any PhotoAnalyzer = StandInAnalyzer(), store: (any LibraryModelStore)? = nil
  ) throws -> LibraryModel {
    try modelAndLibrary(of: photos, access: access, analyzer: analyzer, store: store).model
  }

  /// A Library Model as `model(of:access:analyzer:store:)` builds it, taking
  /// `pace` for each thumbnail, holding after `holdingAfter` Photos, and
  /// granting `whenAsked` when the app asks for full Access, as the in-memory
  /// library does, together with its in-memory library, for a test that
  /// watches the library or changes it between Scans.
  @MainActor
  func modelAndLibrary(
    of photos: [GeneratedPhoto], pace: Duration = .zero, access: LibraryAccess = .full,
    whenAsked: LibraryAccess? = .full, holdingAfter held: Int? = nil,
    analyzer: any PhotoAnalyzer = StandInAnalyzer(), store: (any LibraryModelStore)? = nil
  ) throws -> (model: LibraryModel, library: InMemoryPhotoLibrary) {
    let library = InMemoryPhotoLibrary(
      photos, pace: pace, access: access, whenAsked: whenAsked, holdingAfter: held)
    let model = LibraryModel(
      library: library, analyzer: analyzer, store: try store ?? SwiftDataStore())
    return (model, library)
  }

  /// A Library Model of the in-memory library of the Photos given, unpaced,
  /// after a first Scan of them: the model, its library, which a test changes
  /// between Scans, its analyzer, watched, and its new store in memory.
  @MainActor
  func scanned(_ photos: [GeneratedPhoto]) async throws -> (
    model: LibraryModel, library: InMemoryPhotoLibrary, analyzer: WatchedAnalyzer,
    store: SwiftDataStore
  ) {
    let analyzer = WatchedAnalyzer()
    let store = try SwiftDataStore()
    let (model, library) = try modelAndLibrary(of: photos, analyzer: analyzer, store: store)
    await model.scan()
    return (model, library, analyzer, store)
  }

  /// A store in memory that holds what a complete Scan of the Photos left in
  /// it: their Analyses, its Photo Groups and its outcome.
  @MainActor
  func storeScanned(_ photos: [GeneratedPhoto]) async throws -> SwiftDataStore {
    let store = try SwiftDataStore()
    let model = try model(of: photos, store: store)
    await model.scan()
    await model.waitUntilTheStoreKeepsWhatItShows()
    return store
  }

  /// A store in memory as a version before this one left it after a complete
  /// Scan of the Photos: their Analyses alone, without Photo Groups or a
  /// Scan outcome.
  @MainActor
  func storeOfAnEarlierVersion(scanning photos: [GeneratedPhoto]) async throws -> SwiftDataStore {
    let store = try SwiftDataStore()
    try await store.save(try await storeScanned(photos).analyses())
    return store
  }

  /// A Scan that a test caught mid-way: the model, its analyzer, which holds
  /// back every analysis after the first few until the test lets them go,
  /// and the task of the running Scan.
  typealias CaughtScan = (model: LibraryModel, analyzer: WatchedAnalyzer, scan: Task<Void, Never>)

  /// Starts a Scan of the in-memory library of the Photos given, unpaced,
  /// on the store given or a new one in memory, and returns it once it has
  /// analyzed `analyzed` Photos, where its analyzer holds it back: until the
  /// Scan stops, or, `holdingThroughAStop`, until the test lets them go. The
  /// Scan is the User's tap, and is submitted to `continuedTaskScheduler`
  /// where one is given; without one, it runs as one whose continued task
  /// iOS refused.
  @MainActor
  func scanCaught(
    after analyzed: Int, of photos: [GeneratedPhoto], store: (any LibraryModelStore)? = nil,
    holdingThroughAStop: Bool = false, continuedTaskScheduler: (any ContinuedTaskScheduler)? = nil
  ) async throws -> CaughtScan {
    try await scanCaught(
      after: analyzed, in: InMemoryPhotoLibrary(photos), store: store,
      holdingThroughAStop: holdingThroughAStop, continuedTaskScheduler: continuedTaskScheduler)
  }

  /// Starts a Scan of the library given, as `scanCaught(after:of:store:)`
  /// does, for a test that watches the library too.
  @MainActor
  func scanCaught(
    after analyzed: Int, in library: any PhotoLibrary, store: (any LibraryModelStore)? = nil,
    holdingThroughAStop: Bool = false, continuedTaskScheduler: (any ContinuedTaskScheduler)? = nil
  ) async throws -> CaughtScan {
    let analyzer = WatchedAnalyzer(letThrough: analyzed, holdingThroughAStop: holdingThroughAStop)
    let model = LibraryModel(
      library: library, analyzer: analyzer, store: try store ?? SwiftDataStore(),
      continuedTaskScheduler: continuedTaskScheduler)
    let scan = Task { await model.scan() }
    try #require(await eventually { model.photosAnalyzed == analyzed })
    return (model, analyzer, scan)
  }

  /// A Scan that a test caught mid-way, as `CaughtScan`, in the continued
  /// task that the Stand-in for iOS's scheduler runs: with the scheduler and
  /// the task.
  typealias CaughtScanInItsContinuedTask = (
    model: LibraryModel, analyzer: WatchedAnalyzer, scan: Task<Void, Never>,
    scheduler: StandInContinuedTaskScheduler, task: StandInContinuedTask
  )

  /// Starts a Scan of twelve Photos as the User's tap, as
  /// `scanCaught(after:of:store:)` does, on the store given or a new one in
  /// memory, and returns it once it has analyzed five, in the continued task
  /// that the Stand-in for iOS's scheduler runs.
  @MainActor
  func scanCaughtInItsContinuedTask(
    store: (any LibraryModelStore)? = nil
  ) async throws -> CaughtScanInItsContinuedTask {
    let scheduler = StandInContinuedTaskScheduler(answer: .runs)
    let (model, analyzer, scan) = try await scanCaught(
      after: 5, of: GeneratedPhoto.distinct(12, idPrefix: "photo"), store: store,
      continuedTaskScheduler: scheduler)
    let task = try #require(scheduler.tasks.first)
    return (model, analyzer, scan, scheduler, task)
  }

  /// How the app ended the continued task: each time it ended it, once it
  /// has, as `eventually` waits for it.
  @MainActor
  func endings(of task: StandInContinuedTask) async -> [StandInContinuedTask.Ending] {
    _ = await eventually { !task.endings.isEmpty }
    return task.endings
  }
#endif
