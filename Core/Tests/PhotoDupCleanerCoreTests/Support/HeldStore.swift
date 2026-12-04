#if DEBUG
  import PhotoDupCleanerCore
  import Synchronization

  /// A store whose first reading of its Analyses reads them at once, and
  /// hands them out only once the test lets it go, so that what it hands out
  /// is what the store held then, whatever a Scan saved or deleted since.
  /// Every later reading hands them out at once. It keeps the Decisions, the
  /// settings, the Photo Groups and the outcome as the store given does.
  final class StoreHeldAfterItsFirstReading: LibraryModelStore {
    private let store: any LibraryModelStore
    private let gate = Gate(letThrough: 0)
    private let readings = Mutex(0)
    private let holding = Mutex(false)

    init(_ store: any LibraryModelStore) {
      self.store = store
    }

    /// Whether the first reading has read the Analyses, and waits for the
    /// test to let it go.
    var isHolding: Bool {
      holding.withLock { $0 }
    }

    /// Hands out the first reading's Analyses.
    func letGo() {
      gate.letGo()
    }

    func analyses() async throws -> [Analysis] {
      let analyses = try await store.analyses()
      let isFirst = readings.withLock { readings in
        readings += 1
        return readings == 1
      }
      if isFirst {
        holding.withLock { $0 = true }
        await gate.pass()
        holding.withLock { $0 = false }
      }
      return analyses
    }

    func save(_ analyses: [Analysis]) async throws {
      try await store.save(analyses)
    }

    func deleteAnalyses(of photoIDs: Set<Photo.ID>) async throws {
      try await store.deleteAnalyses(of: photoIDs)
    }

    func decisions() async throws -> [Decision] {
      try await store.decisions()
    }

    func save(_ decision: Decision) async throws {
      try await store.save(decision)
    }

    func deleteDecisions(on photoIDs: [Set<Photo.ID>]) async throws {
      try await store.deleteDecisions(on: photoIDs)
    }

    func settings() async throws -> Settings? {
      try await store.settings()
    }

    func save(_ settings: Settings) async throws {
      try await store.save(settings)
    }

    func photoGroups() async throws -> [PhotoGroup] {
      try await store.photoGroups()
    }

    func save(_ photoGroups: [PhotoGroup]) async throws {
      try await store.save(photoGroups)
    }

    func scanOutcome() async throws -> ScanOutcome {
      try await store.scanOutcome()
    }

    func save(_ outcome: ScanOutcome) async throws {
      try await store.save(outcome)
    }
  }
#endif
