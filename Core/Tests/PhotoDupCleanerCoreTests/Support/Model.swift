#if DEBUG
  import PhotoDupCleanerCore
  import Testing

  /// A Library Model of the in-memory library of the Photos given, unpaced
  /// and with the Access given, with the analyzer given and the store given
  /// or a new one in memory.
  @MainActor
  func model(
    of photos: [GeneratedPhoto], access: LibraryAccess = .full,
    analyzer: any PhotoAnalyzer = StandInAnalyzer(), store: (any AnalysisStore)? = nil
  ) throws -> LibraryModel {
    try libraryAndModel(of: photos, access: access, analyzer: analyzer, store: store).model
  }

  /// The in-memory library of the Photos given, unpaced, with the Access
  /// given and the Access the User grants when the app asks (`whenAsked` of
  /// `InMemoryPhotoLibrary`), and a Library Model of it, as `model(of:)`
  /// builds it: for a test that watches the library as well as the model.
  @MainActor
  func libraryAndModel(
    of photos: [GeneratedPhoto], access: LibraryAccess = .full,
    whenAsked: LibraryAccess? = .full, analyzer: any PhotoAnalyzer = StandInAnalyzer(),
    store: (any AnalysisStore)? = nil
  ) throws -> (library: InMemoryPhotoLibrary, model: LibraryModel) {
    let library = InMemoryPhotoLibrary(photos, access: access, whenAsked: whenAsked)
    let model = LibraryModel(
      library: library, analyzer: analyzer, store: try store ?? SwiftDataStore())
    return (library, model)
  }

  /// A Scan that a test caught mid-way: the model, its analyzer, which holds
  /// back every analysis after the first few until the test lets them go,
  /// and the task of the running Scan.
  typealias CaughtScan = (model: LibraryModel, analyzer: WatchedAnalyzer, scan: Task<Void, Never>)

  /// Starts a Scan of the in-memory library of the Photos given, unpaced,
  /// on the store given or a new one in memory, and returns it once it has
  /// analyzed `analyzed` Photos, where its analyzer holds it back: until the
  /// Scan stops, or, `holdingThroughAStop`, until the test lets them go.
  @MainActor
  func scanCaught(
    after analyzed: Int, of photos: [GeneratedPhoto], store: (any AnalysisStore)? = nil,
    holdingThroughAStop: Bool = false
  ) async throws -> CaughtScan {
    try await scanCaught(
      after: analyzed, in: InMemoryPhotoLibrary(photos), store: store,
      holdingThroughAStop: holdingThroughAStop)
  }

  /// Starts a Scan of the library given, as `scanCaught(after:of:store:)`
  /// does, for a test that watches the library too.
  @MainActor
  func scanCaught(
    after analyzed: Int, in library: any PhotoLibrary, store: (any AnalysisStore)? = nil,
    holdingThroughAStop: Bool = false
  ) async throws -> CaughtScan {
    let analyzer = WatchedAnalyzer(letThrough: analyzed, holdingThroughAStop: holdingThroughAStop)
    let model = LibraryModel(
      library: library, analyzer: analyzer, store: try store ?? SwiftDataStore())
    let scan = Task { await model.scan() }
    try #require(await eventually { model.photosAnalyzed == analyzed })
    return (model, analyzer, scan)
  }
#endif
