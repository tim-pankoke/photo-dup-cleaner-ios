#if DEBUG
  import PhotoDupCleanerCore

  /// A Library Model of the in-memory library of the Photos given, unpaced,
  /// with the analyzer given and the store given or a new one in memory.
  @MainActor
  func model(
    of photos: [GeneratedPhoto], analyzer: any PhotoAnalyzer = StandInAnalyzer(),
    store: (any AnalysisStore)? = nil
  ) throws -> LibraryModel {
    LibraryModel(
      library: InMemoryPhotoLibrary(photos), analyzer: analyzer,
      store: try store ?? SwiftDataStore())
  }
#endif
