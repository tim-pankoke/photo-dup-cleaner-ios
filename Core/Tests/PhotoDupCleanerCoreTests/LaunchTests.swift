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
    let model = try Launch(
      arguments: arguments("--stand-ins", "small"), storeDirectory: temporaryDirectory()
    ).model

    await model.scan()

    #expect(model.photosInLibrary == 12)
    #expect(model.photosAnalyzed == 12)
  }

  @MainActor @Test func theStandInsArgumentCountsAmongOtherArguments() async throws {
    let model = try Launch(
      arguments: arguments("-NSDoubleLocalizedStrings", "NO", "--stand-ins", "small", "--verbose"),
      storeDirectory: temporaryDirectory()
    ).model

    await model.scan()

    #expect(model.photosInLibrary == 12)
  }

  @MainActor @Test func theStandInsOfTheEmptyFixtureHoldNoPhoto() async throws {
    let model = try Launch(
      arguments: arguments("--stand-ins", "empty"), storeDirectory: temporaryDirectory()
    ).model

    await model.scan()

    #expect(model.scanState == .complete)
    #expect(model.photosInLibrary == 0)
  }

  @MainActor @Test func withoutALaunchArgumentTheAppRunsOnAnEmptyLibraryWithFullAccess()
    async throws
  {
    let model = try Launch(
      arguments: arguments(), storeDirectory: temporaryDirectory()
    ).model
    #expect(model.access == .full)

    await model.scan()

    #expect(model.scanState == .complete)
    #expect(model.photosInLibrary == 0)
    #expect(model.photosAnalyzed == 0)
  }

  @MainActor @Test func theStandInsOfTheLimitedFixtureStartWithLimitedAccessToItsSelectedPhotos()
    async throws
  {
    let model = try Launch(
      arguments: arguments("--stand-ins", "limited"), storeDirectory: temporaryDirectory()
    ).model
    #expect(model.access == .limited)

    await model.scan()

    #expect(model.photosInLibrary == 5)
    #expect(model.photosAnalyzed == 5)
  }

  @MainActor
  @Test(
    "The access argument starts the Stand-ins with the Access it names",
    arguments: [
      ("not-yet-asked", LibraryAccess.notYetAsked), ("full", .full), ("limited", .limited),
      ("denied", .denied), ("restricted", .restricted),
    ])
  func theAccessArgumentStartsTheStandInsWithTheAccessItNames(name: String, access: LibraryAccess)
    throws
  {
    let model = try Launch(
      arguments: arguments("--stand-ins", "small", "--access", name),
      storeDirectory: temporaryDirectory()
    ).model

    #expect(model.access == access)
  }

  @MainActor
  @Test(
    "On the Stand-ins not yet asked, the first Scan waits for the answer in their alert",
    .waitLimit,
    arguments: [
      ("small", LibraryAccess.full, 12), ("limited", .limited, 5), ("small", .denied, 0),
    ])
  func onTheStandInsNotYetAskedTheFirstScanWaitsForTheAnswerInTheirAlert(
    fixture: String, answer: LibraryAccess, analyzed: Int
  ) async throws {
    let launch = try Launch(
      arguments: arguments("--stand-ins", fixture, "--access", "not-yet-asked"),
      storeDirectory: temporaryDirectory())
    let model = launch.model
    let standIns = try #require(launch.standIns)

    let scan = Task { await model.scan() }
    #expect(await eventually { model.isAskingForAccess })
    standIns.answer(answer)
    await scan.value

    #expect(model.access == answer)
    #expect(model.photosAnalyzed == analyzed)
  }

  @MainActor @Test func withoutTheStandInsArgumentTheLaunchHandsTheAppNoStandIns() throws {
    let launch = try Launch(arguments: arguments(), storeDirectory: temporaryDirectory())

    #expect(launch.standIns == nil)
  }

  @MainActor @Test func theAccessArgumentWithAnUnknownAccessStopsTheLaunch() {
    #expect(throws: LaunchArgumentError.unknownAccess("all")) {
      try Launch(
        arguments: arguments("--stand-ins", "small", "--access", "all"),
        storeDirectory: temporaryDirectory())
    }
  }

  @MainActor @Test func theAccessArgumentWithoutAnAccessStopsTheLaunch() {
    #expect(throws: LaunchArgumentError.missingAccess) {
      try Launch(
        arguments: arguments("--stand-ins", "small", "--access"),
        storeDirectory: temporaryDirectory())
    }
  }

  @MainActor @Test func theAccessArgumentWithoutTheStandInsStopsTheLaunch() {
    #expect(throws: LaunchArgumentError.accessWithoutStandIns) {
      try Launch(
        arguments: arguments("--access", "denied"), storeDirectory: temporaryDirectory())
    }
  }

  @MainActor @Test(.waitLimit) func aScanOfTheLargeFixtureIsPacedSoThatItCanBeCaughtMidWay()
    async throws
  {
    let model = try Launch(
      arguments: arguments("--stand-ins", "large"), storeDirectory: temporaryDirectory()
    ).model
    let scan = Task { await model.scan() }

    #expect(await eventually { model.photosAnalyzed > 0 })
    #expect(model.scanState == .running)
    #expect(model.photosAnalyzed < 100)
    model.cancel()
    await scan.value
    #expect(model.scanState == .cancelled)
    #expect(model.photosInLibrary == 100)
  }

  /// Held, the Scan does not go on in twice the time the Fixture's pace
  /// gives the next four Photos.
  @MainActor @Test(.waitLimit, arguments: [0, 4])
  func theHoldAfterArgumentHoldsTheScanOfTheStandInsOnceItIsDoneWithThatManyPhotos(
    holdingAfter held: Int
  ) async throws {
    let model = try Launch(
      arguments: arguments("--stand-ins", "large", "--hold-after", "\(held)"),
      storeDirectory: temporaryDirectory()
    ).model
    let scan = Task { await model.scan() }

    #expect(await eventually { model.progress != nil && model.photosDone == held })
    try await Task.sleep(for: Fixture.large.pace * 2)
    #expect(model.photosDone == held)
    #expect(model.scanState == .running)
    model.cancel()
    await scan.value
    #expect(model.photosAnalyzed == held)
  }

  @MainActor @Test func withoutTheStandInsArgumentTheHoldAfterArgumentHoldsNothing() async throws {
    let model = try Launch(
      arguments: arguments("--hold-after", "0"), storeDirectory: temporaryDirectory()
    ).model

    await model.scan()

    #expect(model.scanState == .complete)
    #expect(model.photosInLibrary == 0)
  }

  @MainActor @Test func theHoldAfterArgumentWithoutACountStopsTheLaunch() {
    #expect(throws: LaunchArgumentError.missingHoldCount) {
      try Launch(
        arguments: arguments("--stand-ins", "small", "--hold-after"),
        storeDirectory: temporaryDirectory())
    }
  }

  /// The count is a whole number from 0 on: 0 holds the Scan before its
  /// first Photo.
  @MainActor @Test(arguments: ["-1", "four", "2.5", ""])
  func theHoldAfterArgumentWithACountThatIsNoWholeNumberFromZeroOnStopsTheLaunch(count: String) {
    #expect(throws: LaunchArgumentError.invalidHoldCount(count)) {
      try Launch(
        arguments: arguments("--stand-ins", "small", "--hold-after", count),
        storeDirectory: temporaryDirectory())
    }
  }

  @MainActor @Test func theStandInsArgumentWithAnUnknownFixtureStopsTheLaunch() {
    #expect(throws: LaunchArgumentError.unknownFixture("unknown")) {
      try Launch(
        arguments: arguments("--stand-ins", "unknown"), storeDirectory: temporaryDirectory())
    }
  }

  @MainActor @Test func theStandInsArgumentWithoutAFixtureStopsTheLaunch() {
    #expect(throws: LaunchArgumentError.missingFixture) {
      try Launch(
        arguments: arguments("--stand-ins"), storeDirectory: temporaryDirectory())
    }
  }

  @MainActor @Test func theEmptyStoreArgumentStartsTheAppWithAnEmptyStore() async throws {
    let directory = temporaryDirectory()
    try await SwiftDataStore(directory: directory).save([analysis(of: "kept-before")])

    _ = try Launch(arguments: arguments("--empty-store"), storeDirectory: directory)

    #expect(try await SwiftDataStore(directory: directory).analyses() == [])
  }

  @MainActor @Test func withoutTheEmptyStoreArgumentTheStoreKeepsItsAnalyses() async throws {
    let directory = temporaryDirectory()
    try await SwiftDataStore(directory: directory).save([analysis(of: "kept-before")])

    _ = try Launch(
      arguments: arguments("--stand-ins", "small"), storeDirectory: directory)

    #expect(
      try await SwiftDataStore(directory: directory).analyses() == [analysis(of: "kept-before")])
  }

  @MainActor @Test func aScanOfTheAppSavesItsAnalysesInTheStoreDirectory() async throws {
    let directory = temporaryDirectory()
    let model = try Launch(
      arguments: arguments("--stand-ins", "small", "--empty-store"), storeDirectory: directory
    ).model

    await model.scan()

    #expect(try await SwiftDataStore(directory: directory).analyses().count == 12)
  }
#endif
