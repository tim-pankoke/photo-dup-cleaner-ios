// Only debug builds of the store tell where its work ran, and so only they
// hold this test (spec 0004, The store away from the main thread).
#if DEBUG
  import Foundation
  import PhotoDupCleanerCore
  import Testing

  /// Each kind of the store's work, as the Library Model asks for it.
  enum StoreWork: CaseIterable, Sendable {
    case fetchingAnalyses, savingAnalyses, deletingAnalyses
    case fetchingDecisions, savingADecision, deletingDecisions
    case fetchingTheSettings, savingTheSettings
    case fetchingThePhotoGroups, savingThePhotoGroups
    case fetchingTheScanOutcome, savingTheScanOutcome
    case fetchingThePhotosNotAnalyzed, savingThePhotosNotAnalyzed

    /// Asks the store for the work, on what `holdingSomethingOfEveryKind()`
    /// saved, from the main actor, as the Library Model asks.
    @MainActor
    func ask(_ store: SwiftDataStore) async throws {
      switch self {
      case .fetchingAnalyses: _ = try await store.analyses()
      case .savingAnalyses: try await store.save([analysis(of: "c"), analysis(of: "d")])
      case .deletingAnalyses: try await store.deleteAnalyses(of: ["a"])
      case .fetchingDecisions: _ = try await store.decisions()
      case .savingADecision: try await store.save(Decision(photoIDs: ["c", "d"], keepers: ["d"]))
      case .deletingDecisions: try await store.deleteDecisions(on: [["a", "b"]])
      case .fetchingTheSettings: _ = try await store.settings()
      case .savingTheSettings: try await store.save(Settings())
      case .fetchingThePhotoGroups: _ = try await store.photoGroups()
      case .savingThePhotoGroups: try await store.save(photoGroupsOfEveryKind)
      case .fetchingTheScanOutcome: _ = try await store.scanOutcome()
      case .savingTheScanOutcome: try await store.save(ScanOutcome.cancelledByTheUser)
      case .fetchingThePhotosNotAnalyzed: _ = try await store.photosNotAnalyzed()
      case .savingThePhotosNotAnalyzed:
        try await store.save(photosNotAnalyzed: ["e": Date(timeIntervalSince1970: 1_780_308_000)])
      }
    }
  }

  /// A store in memory that holds something of every kind it keeps, so that
  /// each fetch and each deletion finds something to work on.
  private func holdingSomethingOfEveryKind() async throws -> SwiftDataStore {
    let store = try SwiftDataStore()
    try await store.save([analysis(of: "a"), analysis(of: "b")])
    try await store.save(Decision(photoIDs: ["a", "b"], keepers: ["a"]))
    try await store.save(Settings(grouping: GroupingSettings(similarityThreshold: 0.25)))
    try await store.save(Array(photoGroupsOfEveryKind.prefix(1)))
    try await store.save(ScanOutcome.complete)
    try await store.save(photosNotAnalyzed: ["f": Date(timeIntervalSince1970: 1_780_308_000)])
    return store
  }

  /// Called from the main actor, as the Library Model calls it, the store does
  /// each kind of its work off the main thread, so that the screen stays free
  /// while it reads and saves on a library of thousands of Photos.
  @MainActor @Test(arguments: StoreWork.allCases)
  func calledFromTheMainActorTheStoreDoesItsWorkOffTheMainThread(work: StoreWork) async throws {
    let store = try await holdingSomethingOfEveryKind()
    let (done, onTheMainThread) = (await store.callsDone, await store.callsDoneOnTheMainThread)

    try await work.ask(store)

    #expect(await store.callsDone == done + 1)
    #expect(await store.callsDoneOnTheMainThread == onTheMainThread)
  }
#endif
