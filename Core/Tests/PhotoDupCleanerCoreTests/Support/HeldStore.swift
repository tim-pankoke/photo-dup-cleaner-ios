#if DEBUG
  import Foundation
  import PhotoDupCleanerCore
  import Synchronization

  /// A store whose first reading of its Analyses, of its Decisions, or of
  /// its order, reads them at once, and hands them out only once the test
  /// lets it go, so that what it hands out is what the store held then,
  /// whatever a Scan saved or deleted since, and so that the test can look at
  /// the model before it has them. Every later reading hands them out at
  /// once. It keeps everything else as the store given does.
  final class StoreHeldAfterItsFirstReading: LibraryModelStore {
    /// What the store holds back the first reading of.
    enum Reading {
      case analyses
      case decisions
      case order
    }

    private let store: any LibraryModelStore
    private let held: Reading
    private let gate = Gate(letThrough: 0)
    private let readings = Mutex(0)
    private let holding = Mutex(false)

    init(_ store: any LibraryModelStore, holding held: Reading = .analyses) {
      self.store = store
      self.held = held
    }

    /// Whether the first reading has read what it holds, and waits for the
    /// test to let it go.
    var isHolding: Bool {
      holding.withLock { $0 }
    }

    /// Hands out what the first reading read.
    func letGo() {
      gate.letGo()
    }

    /// Hands out what was read, once the test lets it go where it is the
    /// first reading of what the store holds back.
    private func handOut<Value>(_ value: Value, of reading: Reading) async -> Value {
      guard reading == held else { return value }
      let isFirst = readings.withLock { readings in
        readings += 1
        return readings == 1
      }
      if isFirst {
        holding.withLock { $0 = true }
        await gate.pass()
        holding.withLock { $0 = false }
      }
      return value
    }

    func analyses() async throws -> [Analysis] {
      await handOut(try await store.analyses(), of: .analyses)
    }

    func save(_ analyses: [Analysis]) async throws {
      try await store.save(analyses)
    }

    func deleteAnalyses(of photoIDs: Set<Photo.ID>) async throws {
      try await store.deleteAnalyses(of: photoIDs)
    }

    func decisions() async throws -> [Decision] {
      await handOut(try await store.decisions(), of: .decisions)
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

    func photoGroupOrder() async throws -> PhotoGroupOrder {
      await handOut(try await store.photoGroupOrder(), of: .order)
    }

    func save(_ order: PhotoGroupOrder) async throws {
      try await store.save(order)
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

    func photosNotAnalyzed() async throws -> [Photo.ID: Date] {
      try await store.photosNotAnalyzed()
    }

    func save(photosNotAnalyzed: [Photo.ID: Date]) async throws {
      try await store.save(photosNotAnalyzed: photosNotAnalyzed)
    }
  }
#endif
