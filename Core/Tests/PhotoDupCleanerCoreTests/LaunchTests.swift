// The launch arguments count in debug builds only; ReleaseBuildTests holds
// what a release build does with them.
#if DEBUG
  import Foundation
  import PhotoDupCleanerCore
  import Testing

  /// As iOS hands them to the app: its own path first.
  private func arguments(_ arguments: String...) -> [String] {
    ["/Applications/PhotoDupCleaner.app/PhotoDupCleaner"] + arguments
  }

  @MainActor @Test func theStandInsArgumentRunsTheAppOnTheFixtureNamed() async throws {
    let model = try LibraryModel.launching(
      arguments: arguments("--stand-ins", "small"), storeDirectory: temporaryDirectory())

    await model.scan()

    #expect(model.photosInLibrary == 12)
    #expect(model.photosAnalyzed == 12)
  }

  @MainActor @Test func theStandInsArgumentCountsAmongOtherArguments() async throws {
    let model = try LibraryModel.launching(
      arguments: arguments("-NSDoubleLocalizedStrings", "NO", "--stand-ins", "small", "--verbose"),
      storeDirectory: temporaryDirectory())

    await model.scan()

    #expect(model.photosInLibrary == 12)
  }

  @MainActor @Test func theStandInsOfTheEmptyFixtureHoldNoPhoto() async throws {
    let model = try LibraryModel.launching(
      arguments: arguments("--stand-ins", "empty"), storeDirectory: temporaryDirectory())

    await model.scan()

    #expect(model.scanState == .complete)
    #expect(model.photosInLibrary == 0)
  }

  @MainActor @Test func withoutALaunchArgumentTheAppRunsOnAnEmptyLibrary() async throws {
    let model = try LibraryModel.launching(
      arguments: arguments(), storeDirectory: temporaryDirectory())

    await model.scan()

    #expect(model.scanState == .complete)
    #expect(model.photosInLibrary == 0)
    #expect(model.photosAnalyzed == 0)
  }

  @MainActor @Test(.waitLimit) func aScanOfTheLargeFixtureIsPacedSoThatItCanBeCaughtMidWay()
    async throws
  {
    let model = try LibraryModel.launching(
      arguments: arguments("--stand-ins", "large"), storeDirectory: temporaryDirectory())
    let scan = Task { await model.scan() }

    #expect(await eventually { model.photosAnalyzed > 0 })
    #expect(model.scanState == .running)
    #expect(model.photosAnalyzed < 100)
    model.cancel()
    await scan.value
    #expect(model.scanState == .cancelled)
    #expect(model.photosInLibrary == 100)
  }

  @MainActor @Test func theStandInsArgumentWithAnUnknownFixtureStopsTheLaunch() {
    #expect(throws: LaunchArgumentError.unknownFixture("unknown")) {
      try LibraryModel.launching(
        arguments: arguments("--stand-ins", "unknown"), storeDirectory: temporaryDirectory())
    }
  }

  @MainActor @Test func theStandInsArgumentWithoutAFixtureStopsTheLaunch() {
    #expect(throws: LaunchArgumentError.missingFixture) {
      try LibraryModel.launching(
        arguments: arguments("--stand-ins"), storeDirectory: temporaryDirectory())
    }
  }

  @MainActor @Test func theEmptyStoreArgumentStartsTheAppWithAnEmptyStore() async throws {
    let directory = temporaryDirectory()
    try await SwiftDataStore(directory: directory).save([analysis(of: "kept-before")])

    _ = try LibraryModel.launching(arguments: arguments("--empty-store"), storeDirectory: directory)

    #expect(try await SwiftDataStore(directory: directory).analyses() == [])
  }

  @MainActor @Test func withoutTheEmptyStoreArgumentTheStoreKeepsItsAnalyses() async throws {
    let directory = temporaryDirectory()
    try await SwiftDataStore(directory: directory).save([analysis(of: "kept-before")])

    _ = try LibraryModel.launching(
      arguments: arguments("--stand-ins", "small"), storeDirectory: directory)

    #expect(
      try await SwiftDataStore(directory: directory).analyses() == [analysis(of: "kept-before")])
  }

  @MainActor @Test func aScanOfTheAppSavesItsAnalysesInTheStoreDirectory() async throws {
    let directory = temporaryDirectory()
    let model = try LibraryModel.launching(
      arguments: arguments("--stand-ins", "small", "--empty-store"), storeDirectory: directory)

    await model.scan()

    #expect(try await SwiftDataStore(directory: directory).analyses().count == 12)
  }
#endif
