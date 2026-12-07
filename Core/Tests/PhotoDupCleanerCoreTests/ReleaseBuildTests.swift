// What a release build does with the launch arguments of debug builds.
// `make check` runs these with `swift test -c release`; in a debug build this
// file holds no test.
#if !DEBUG
  import Foundation
  import PhotoDupCleanerCore
  import Testing

  /// A release build's launch with the arguments given, after its own path,
  /// on the library given in place of the real one, with the scheduler of
  /// continued tasks given in place of iOS's, and with its store in the
  /// directory given, or else in one of its own.
  @MainActor
  private func launch(
    _ arguments: String..., library: any PhotoLibrary = StripedLibrary(2),
    continuedTaskScheduler: any ContinuedTaskScheduler = CountingContinuedTaskScheduler(),
    storeDirectory: URL = temporaryDirectory()
  ) throws -> Launch {
    try Launch(
      arguments: ["PhotoDupCleaner"] + arguments, library: library,
      continuedTaskScheduler: continuedTaskScheduler, storeDirectory: storeDirectory)
  }

  @MainActor @Test func aReleaseBuildIgnoresTheStandInsArgumentAndRunsOnTheRealLibrary()
    async throws
  {
    let model = try launch("--stand-ins", "small").model

    await model.scan()

    #expect(model.scanState == .complete)
    #expect(model.photosInLibrary == 2)
  }

  @MainActor @Test func aReleaseBuildIgnoresTheStandInsArgumentEvenWithAnUnknownFixture() throws {
    _ = try launch("--stand-ins", "unknown")
  }

  @MainActor @Test func aReleaseBuildIgnoresTheAccessArgumentAndRunsWithTheRealLibrarysAccess()
    throws
  {
    let model = try launch("--stand-ins", "small", "--access", "denied").model

    #expect(model.access == .full)
    #expect(model.canStartScan)
  }

  @MainActor @Test func aReleaseBuildIgnoresTheAccessArgumentEvenWithoutTheStandIns() throws {
    _ = try launch("--access", "unknown")
  }

  @MainActor @Test func aReleaseBuildIgnoresTheHoldAfterArgumentEvenWithoutACount() async throws {
    let model = try launch("--stand-ins", "small", "--hold-after").model

    await model.scan()

    #expect(model.scanState == .complete)
    #expect(model.photosInLibrary == 2)
  }

  @MainActor @Test func aReleaseBuildIgnoresTheReadingPaceArgumentEvenWithoutSeconds()
    async throws
  {
    let model = try launch("--stand-ins", "small", "--reading-pace").model

    await model.scan()

    #expect(model.scanState == .complete)
    #expect(model.photosInLibrary == 2)
  }

  @MainActor @Test func aReleaseBuildIgnoresTheOriginalPaceArgumentEvenWithoutSeconds()
    async throws
  {
    let model = try launch("--stand-ins", "small", "--original-pace").model

    await model.scan()

    #expect(model.scanState == .complete)
    #expect(model.photosInLibrary == 2)
  }

  @MainActor @Test func aReleaseBuildIgnoresTheContinuedTaskArgumentAndSubmitsTheScanToIOS()
    async throws
  {
    let iOS = CountingContinuedTaskScheduler()
    let model = try launch(
      "--stand-ins", "small", "--continued-task", "runs", continuedTaskScheduler: iOS
    )
    .model

    await model.scan()

    #expect(model.scanState == .complete)
    #expect(iOS.submissions == 1)
  }

  @MainActor @Test func aReleaseBuildIgnoresTheContinuedTaskArgumentEvenWithoutAnAnswer() throws {
    _ = try launch("--continued-task")
  }

  @MainActor @Test func aReleaseBuildIgnoresTheStoreOfSpec0001Argument() async throws {
    let directory = temporaryDirectory()
    try await SwiftDataStore(directory: directory).save(ScanOutcome.complete)

    _ = try launch("--store-of-spec-0001", storeDirectory: directory)

    #expect(try await SwiftDataStore(directory: directory).scanOutcome() == .complete)
  }

  @MainActor @Test func aReleaseBuildIgnoresTheEmptyStoreArgument() async throws {
    let directory = temporaryDirectory()
    try await SwiftDataStore(directory: directory).save([analysis(of: "kept-before")])

    _ = try launch("--empty-store", storeDirectory: directory)

    #expect(
      try await SwiftDataStore(directory: directory).analyses() == [analysis(of: "kept-before")])
  }

  // Vision gives real results on the Mac only (ADR 0003).
  #if os(macOS)
    /// It analyzes with Vision, the only analyzer a release build holds, and
    /// keeps the Analyses in its store, where a debug build's Stand-in
    /// analyzer keeps them in memory.
    @MainActor @Test func aReleaseBuildIgnoresTheStandInAnalyzerArgument() async throws {
      let directory = temporaryDirectory()
      let model = try launch("--stand-in-analyzer", storeDirectory: directory).model

      await model.scan()

      #expect(model.photosAnalyzed == 2)
      #expect(
        try await SwiftDataStore(directory: directory).analyses().map(\.photoID) == [
          "photo-1", "photo-2",
        ])
    }
  #endif
#endif
