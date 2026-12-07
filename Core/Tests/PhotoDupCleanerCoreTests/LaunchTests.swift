// The launch arguments count in debug builds only; ReleaseBuildTests holds
// what a release build does with them.
#if DEBUG
  import Foundation
  import PhotoDupCleanerCore
  import Testing

  /// The app's launch with the arguments given, after its own path, as iOS
  /// hands them over, on the library given in place of the real one, with
  /// the scheduler of continued tasks given in place of iOS's, and with its
  /// store in the directory given, or else in one of its own.
  @MainActor
  private func launch(
    _ arguments: String..., library: any PhotoLibrary = InMemoryPhotoLibrary([]),
    continuedTaskScheduler: any ContinuedTaskScheduler = CountingContinuedTaskScheduler(),
    storeDirectory: URL = temporaryDirectory()
  ) throws -> Launch {
    try launch(
      arguments, library: library, continuedTaskScheduler: continuedTaskScheduler,
      storeDirectory: storeDirectory)
  }

  /// The app's launch with the arguments of the list, as a test with
  /// arguments has them, and otherwise as above.
  @MainActor
  private func launch(
    _ arguments: [String], library: any PhotoLibrary,
    continuedTaskScheduler: any ContinuedTaskScheduler = CountingContinuedTaskScheduler(),
    storeDirectory: URL
  ) throws -> Launch {
    try Launch(
      arguments: ["/Applications/PhotoDupCleaner.app/PhotoDupCleaner"] + arguments,
      library: library, continuedTaskScheduler: continuedTaskScheduler,
      storeDirectory: storeDirectory)
  }

  /// A library of three Photos that every analyzer can analyze, under the
  /// Access given, which a test hands the launch in place of the real one.
  private func libraryOfThreePhotos(access: LibraryAccess = .full) -> InMemoryPhotoLibrary {
    InMemoryPhotoLibrary(GeneratedPhoto.distinct(3, idPrefix: "photo"), access: access)
  }

  /// What the analyzer finds in the thumbnail the library hands out of each
  /// Photo it holds, in the order of their identifiers, as the store keeps
  /// their Analyses.
  private func findings(
    of analyzer: any PhotoAnalyzer, in library: InMemoryPhotoLibrary
  ) async throws -> [Analysis.Findings] {
    var findings: [Analysis.Findings] = []
    for photo in await library.photos().sorted(by: { $0.id < $1.id }) {
      findings.append(try await analyzer.analyze(library.thumbnail(of: photo).image))
    }
    return findings
  }

  @MainActor @Test func theStandInsArgumentRunsTheAppOnTheFixtureNamed() async throws {
    let model = try launch("--stand-ins", "small").model

    await model.scan()

    #expect(model.photosInLibrary == 12)
    #expect(model.photosAnalyzed == 12)
  }

  @MainActor @Test func theStandInsArgumentRunsTheAppOnTheFixtureInPlaceOfTheRealLibrary()
    async throws
  {
    let model = try launch("--stand-ins", "small", library: libraryOfThreePhotos()).model

    await model.scan()

    #expect(model.photosInLibrary == 12)
  }

  @MainActor @Test func theStandInsArgumentCountsAmongOtherArguments() async throws {
    let model = try launch("-NSDoubleLocalizedStrings", "NO", "--stand-ins", "small", "--verbose")
      .model

    await model.scan()

    #expect(model.photosInLibrary == 12)
  }

  @MainActor @Test func theStandInsOfTheEmptyFixtureHoldNoPhoto() async throws {
    let model = try launch("--stand-ins", "empty").model

    await model.scan()

    #expect(model.scanState == .complete)
    #expect(model.photosInLibrary == 0)
  }

  @MainActor @Test func withoutALaunchArgumentTheAppRunsOnTheRealLibraryWithItsAccess()
    async throws
  {
    let library = libraryOfThreePhotos(access: .notYetAsked)
    let model = try launch(library: library).model
    #expect(model.access == .notYetAsked)

    await model.scan()

    #expect(library.fullAccessRequests == 1)
    #expect(model.access == .full)
    #expect(model.scanState == .complete)
    #expect(model.photosInLibrary == 3)
  }

  @MainActor @Test func withoutALaunchArgumentTheLaunchHandsTheAppNoStandIns() throws {
    #expect(try launch(library: libraryOfThreePhotos()).standIns == nil)
  }

  @MainActor @Test func withoutALaunchArgumentAScanOfAnEmptyRealLibraryCompletes() async throws {
    let model = try launch(library: InMemoryPhotoLibrary([])).model

    await model.scan()

    #expect(model.scanState == .complete)
    #expect(model.photosInLibrary == 0)
    #expect(model.photosAnalyzed == 0)
  }

  // Vision gives real results on the Mac only (ADR 0003).
  #if os(macOS)
    /// One Photo is of a single gray level, which Vision analyzes and the
    /// Stand-in analyzer cannot.
    @MainActor @Test func withoutALaunchArgumentTheAppAnalyzesTheRealLibraryWithVision()
      async throws
    {
      let photos = GeneratedPhoto.distinct(3, idPrefix: "photo")
      let library = InMemoryPhotoLibrary([photos[0], photos[1].unanalyzable(), photos[2]])
      let directory = temporaryDirectory()
      let model = try launch(library: library, storeDirectory: directory).model

      await model.scan()

      #expect(model.photosAnalyzed == 3)
      #expect(model.photosNotAnalyzed == 0)
      let stored = try await SwiftDataStore(directory: directory).analyses().map(\.findings)
      #expect(try await stored == findings(of: VisionAnalyzer(), in: library))
    }
  #endif

  @MainActor @Test func withoutALaunchArgumentTheAppKeepsItsAnalysesInItsStoreDirectory()
    async throws
  {
    let directory = temporaryDirectory()
    let model = try launch(library: libraryOfThreePhotos(), storeDirectory: directory).model

    await model.scan()

    #expect(
      try await SwiftDataStore(directory: directory).analyses().map(\.photoID) == [
        "photo-1", "photo-2", "photo-3",
      ])
  }

  /// The Stand-in analyzer cannot analyze an image of a single gray level,
  /// which Vision analyzes
  /// (`docs/research/vision-photokit-swiftdata-in-tests.md`).
  @MainActor @Test func theStandInAnalyzerArgumentAnalyzesTheRealLibraryWithTheStandInAnalyzer()
    async throws
  {
    let photos = GeneratedPhoto.distinct(3, idPrefix: "photo")
    let library = InMemoryPhotoLibrary([photos[0], photos[1].unanalyzable(), photos[2]])
    let launch = try launch("--stand-in-analyzer", library: library)
    let model = launch.model

    await model.scan()

    #expect(launch.standIns == nil)
    #expect(model.photosInLibrary == 3)
    #expect(model.photosAnalyzed == 2)
    #expect(model.photosNotAnalyzed == 1)
  }

  /// Its Analyses are the Stand-in analyzer's, not Vision's, and so never
  /// meet those of the Vision analyzer in its store: a launch without the
  /// argument would take them as up to date. The store stays as it is, also
  /// beside `--empty-store`, since the app does not open it.
  @MainActor @Test(arguments: [[], ["--empty-store"]])
  func theStandInAnalyzerArgumentKeepsItsAnalysesOutOfTheStore(besides arguments: [String])
    async throws
  {
    let directory = temporaryDirectory()
    try await SwiftDataStore(directory: directory).save([analysis(of: "kept-before")])
    let model = try launch(
      ["--stand-in-analyzer"] + arguments, library: libraryOfThreePhotos(),
      storeDirectory: directory
    ).model

    await model.scan()

    #expect(model.photosAnalyzed == 3)
    #expect(
      try await SwiftDataStore(directory: directory).analyses() == [analysis(of: "kept-before")])
  }

  /// So each launch with it analyzes every Photo again, as the smoke test
  /// needs to show that their thumbnails load.
  @MainActor @Test func aLaunchWithTheStandInAnalyzerArgumentFindsNoAnalysisOfAnEarlierOne()
    async throws
  {
    let directory = temporaryDirectory()
    let library = libraryOfThreePhotos()
    await (try launch("--stand-in-analyzer", library: library, storeDirectory: directory))
      .model.scan()

    let model = try launch("--stand-in-analyzer", library: library, storeDirectory: directory)
      .model
    await model.scan()

    #expect(library.thumbnailRequests.count == 6)
    #expect(model.photosAnalyzed == 3)
  }

  @MainActor @Test func theStandInAnalyzerArgumentBesideTheStandInsChangesNothing() async throws {
    let directory = temporaryDirectory()
    let launch = try launch(
      "--stand-ins", "small", "--stand-in-analyzer", library: libraryOfThreePhotos(),
      storeDirectory: directory)

    await launch.model.scan()

    #expect(launch.standIns != nil)
    #expect(launch.model.photosAnalyzed == 12)
    #expect(try await SwiftDataStore(directory: directory).analyses().count == 12)
  }

  @MainActor @Test func theStandInsOfTheLimitedFixtureStartWithLimitedAccessToItsSelectedPhotos()
    async throws
  {
    let model = try launch("--stand-ins", "limited").model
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
    let model = try launch("--stand-ins", "small", "--access", name).model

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
    let launch = try launch("--stand-ins", fixture, "--access", "not-yet-asked")
    let model = launch.model
    let standIns = try #require(launch.standIns)

    let scan = Task { await model.scan() }
    #expect(await eventually { model.isAskingForAccess })
    standIns.answer(answer)
    await scan.value

    #expect(model.access == answer)
    #expect(model.photosAnalyzed == analyzed)
  }

  @MainActor @Test func theAccessArgumentWithAnUnknownAccessStopsTheLaunch() {
    #expect(throws: LaunchArgumentError.unknownAccess("all")) {
      try launch("--stand-ins", "small", "--access", "all")
    }
  }

  @MainActor @Test func theAccessArgumentWithoutAnAccessStopsTheLaunch() {
    #expect(throws: LaunchArgumentError.missingAccess) {
      try launch("--stand-ins", "small", "--access")
    }
  }

  @MainActor @Test func theAccessArgumentWithoutTheStandInsStopsTheLaunch() {
    #expect(throws: LaunchArgumentError.accessWithoutStandIns) {
      try launch("--access", "denied")
    }
  }

  @MainActor @Test(.waitLimit) func aScanOfTheLargeFixtureIsPacedSoThatItCanBeCaughtMidWay()
    async throws
  {
    let model = try launch("--stand-ins", "large").model
    let scan = Task { await model.scan() }

    #expect(await eventually { model.photosAnalyzed > 0 })
    #expect(model.scanState == .running)
    #expect(model.photosAnalyzed < 100)
    model.cancel()
    await scan.value
    #expect(model.scanState == .cancelled)
    #expect(model.photosInLibrary == 100)
  }

  @MainActor @Test func withoutALaunchArgumentATappedScanIsSubmittedToIOS() async throws {
    let iOS = CountingContinuedTaskScheduler()
    let model = try launch(library: libraryOfThreePhotos(), continuedTaskScheduler: iOS).model

    await model.scan()

    #expect(iOS.submissions == 1)
  }

  /// A Scan of the Stand-ins, held once it is done with two Photos, as the
  /// app leaves the foreground.
  @MainActor
  private func scanOfTheStandInsAsTheAppLeaves(
    _ arguments: String..., submittingTo iOS: any ContinuedTaskScheduler
  ) async throws -> LibraryModel.ScanState {
    let model = try launch(
      ["--stand-ins", "large", "--hold-after", "2"] + arguments, library: InMemoryPhotoLibrary([]),
      continuedTaskScheduler: iOS, storeDirectory: temporaryDirectory()
    ).model
    let scan = Task { await model.scan() }
    try #require(await eventually { model.progress != nil && model.photosDone == 2 })

    model.leaveTheForeground()

    let state = model.scanState
    model.cancel()
    await scan.value
    return state
  }

  /// As the simulator refuses it, so that a Scan of the Stand-ins pauses as
  /// the app leaves.
  @MainActor @Test(.waitLimit)
  func onTheStandInsATappedScanIsSubmittedToTheirSchedulerWhichRefusesItsTask() async throws {
    let iOS = CountingContinuedTaskScheduler()

    #expect(try await scanOfTheStandInsAsTheAppLeaves(submittingTo: iOS) == .paused)
    #expect(iOS.submissions == 0)
  }

  @MainActor
  @Test(.waitLimit, arguments: [("runs", LibraryModel.ScanState.running), ("refuses", .paused)])
  func theContinuedTaskArgumentHasTheStandInsRunOrRefuseTheTaskOfATappedScan(
    answer: String, stateAsTheAppLeaves: LibraryModel.ScanState
  ) async throws {
    let iOS = CountingContinuedTaskScheduler()

    #expect(
      try await scanOfTheStandInsAsTheAppLeaves("--continued-task", answer, submittingTo: iOS)
        == stateAsTheAppLeaves)
    #expect(iOS.submissions == 0)
  }

  @MainActor @Test func withoutTheStandInsArgumentTheContinuedTaskArgumentChangesNothing()
    async throws
  {
    let iOS = CountingContinuedTaskScheduler()
    let model = try launch(
      "--continued-task", "runs", "--stand-in-analyzer", library: libraryOfThreePhotos(),
      continuedTaskScheduler: iOS
    )
    .model

    await model.scan()

    #expect(iOS.submissions == 1)
  }

  @MainActor @Test func theContinuedTaskArgumentWithoutAnAnswerStopsTheLaunch() {
    #expect(throws: LaunchArgumentError.missingContinuedTaskAnswer) {
      try launch("--stand-ins", "small", "--continued-task")
    }
  }

  @MainActor @Test(arguments: ["run", "refused", "ends", ""])
  func theContinuedTaskArgumentWithAnUnknownAnswerStopsTheLaunch(answer: String) {
    #expect(throws: LaunchArgumentError.unknownContinuedTaskAnswer(answer)) {
      try launch("--stand-ins", "small", "--continued-task", answer)
    }
  }

  /// So that a person, or a UI test, sees the full-screen view's progress
  /// while the Original loads.
  @MainActor @Test func onTheStandInsEachOriginalTakesTheOriginalPace() async throws {
    let launch = try launch("--stand-ins", "copies-far-apart")
    let photo = try #require(await launch.standIns?.photos().first)

    let took = await ContinuousClock().measure {
      #expect(await launch.model.original(of: photo) != nil)
    }

    #expect(took >= Fixture.originalPace)
  }

  /// Held, the Scan does not go on in twice the time the Fixture's pace
  /// gives the next four Photos.
  @MainActor @Test(.waitLimit, arguments: [0, 4])
  func theHoldAfterArgumentHoldsTheScanOfTheStandInsOnceItIsDoneWithThatManyPhotos(
    holdingAfter held: Int
  ) async throws {
    let model = try launch("--stand-ins", "large", "--hold-after", "\(held)").model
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
    let model = try launch(
      "--hold-after", "0", "--stand-in-analyzer", library: libraryOfThreePhotos()
    )
    .model

    await model.scan()

    #expect(model.scanState == .complete)
    #expect(model.photosAnalyzed == 3)
  }

  @MainActor @Test func theHoldAfterArgumentWithoutACountStopsTheLaunch() {
    #expect(throws: LaunchArgumentError.missingHoldCount) {
      try launch("--stand-ins", "small", "--hold-after")
    }
  }

  /// The count is a whole number from 0 on: 0 holds the Scan before its
  /// first Photo.
  @MainActor @Test(arguments: ["-1", "four", "2.5", ""])
  func theHoldAfterArgumentWithACountThatIsNoWholeNumberFromZeroOnStopsTheLaunch(count: String) {
    #expect(throws: LaunchArgumentError.invalidHoldCount(count)) {
      try launch("--stand-ins", "small", "--hold-after", count)
    }
  }

  /// The Stand-ins' library takes its reading pace each time it hands out
  /// its Photos (`InMemoryPhotoLibraryTests`).
  @MainActor @Test
  func theReadingPaceArgumentHasTheStandInsTakeThatManySecondsToHandOutTheirPhotos() throws {
    let launch = try launch("--stand-ins", "small", "--reading-pace", "1")

    #expect(launch.standIns?.readingPace == .seconds(1))
  }

  @MainActor @Test func withAReadingPaceOfZeroSecondsTheStandInsHandOutTheirPhotosAtOnce() throws {
    let launch = try launch("--stand-ins", "small", "--reading-pace", "0")

    #expect(launch.standIns?.readingPace == .zero)
  }

  @MainActor @Test func withoutTheReadingPaceArgumentTheStandInsHandOutTheirPhotosAtOnce() throws {
    #expect(try launch("--stand-ins", "small").standIns?.readingPace == .zero)
  }

  @MainActor @Test(.waitLimit)
  func withoutTheStandInsArgumentTheReadingPaceArgumentChangesNothing() async throws {
    let launch = try launch(
      "--reading-pace", "2", "--stand-in-analyzer", library: libraryOfThreePhotos())

    await launch.model.scan()

    #expect(launch.standIns == nil)
    #expect(launch.model.photosAnalyzed == 3)
  }

  @MainActor @Test func theReadingPaceArgumentWithoutSecondsStopsTheLaunch() {
    #expect(throws: LaunchArgumentError.missingReadingPace) {
      try launch("--stand-ins", "small", "--reading-pace")
    }
  }

  @MainActor @Test(arguments: ["-1", "ten", "2.5", ""])
  func theReadingPaceArgumentWithSecondsThatAreNoWholeNumberFromZeroOnStopsTheLaunch(
    seconds: String
  ) {
    #expect(throws: LaunchArgumentError.invalidReadingPace(seconds)) {
      try launch("--stand-ins", "small", "--reading-pace", seconds)
    }
  }

  /// The Stand-ins' library takes its Original's pace for each Original
  /// (`InMemoryPhotoLibraryTests`).
  @MainActor @Test
  func theOriginalPaceArgumentHasTheStandInsTakeThatManySecondsForEachOriginal() throws {
    let launch = try launch("--stand-ins", "small", "--original-pace", "1")

    #expect(launch.standIns?.originalPace == .seconds(1))
  }

  /// As on the iPhone, where an Original comes in a fraction of a second, so
  /// that it may come while a swipe in the full-screen view still moves.
  @MainActor @Test func withAnOriginalPaceOfZeroSecondsTheStandInsHandOutEachOriginalAtOnce()
    throws
  {
    let launch = try launch("--stand-ins", "small", "--original-pace", "0")

    #expect(launch.standIns?.originalPace == .zero)
  }

  @MainActor @Test
  func withoutTheOriginalPaceArgumentTheStandInsTakeTheFixturesPaceForEachOriginal()
    throws
  {
    #expect(try launch("--stand-ins", "small").standIns?.originalPace == Fixture.originalPace)
  }

  @MainActor @Test func theOriginalPaceArgumentWithoutSecondsStopsTheLaunch() {
    #expect(throws: LaunchArgumentError.missingOriginalPace) {
      try launch("--stand-ins", "small", "--original-pace")
    }
  }

  @MainActor @Test(arguments: ["-1", "ten", "2.5", ""])
  func theOriginalPaceArgumentWithSecondsThatAreNoWholeNumberFromZeroOnStopsTheLaunch(
    seconds: String
  ) {
    #expect(throws: LaunchArgumentError.invalidOriginalPace(seconds)) {
      try launch("--stand-ins", "small", "--original-pace", seconds)
    }
  }

  @MainActor @Test func theStandInsOfAFixtureThatChangesWhileTheAppIsAwayChangeOnceTheAppLeft()
    async throws
  {
    let standIns = try #require(try launch("--stand-ins", "series-changing-while-away").standIns)

    standIns.appLeftTheForeground()

    let whileAway = try #require(Fixture.seriesChangingWhileAway.photosWhileAway)
    #expect(Set(await standIns.photos().map(\.id)) == Set(whileAway.map(\.photo.id)))
  }

  @MainActor @Test(.waitLimit) func onTheStandInsADeletionWaitsForTheAnswerInTheirQuestion()
    async throws
  {
    let standIns = try #require(try launch("--stand-ins", "small").standIns)
    #expect(standIns.showsTheQuestionToDelete)
    let deleting = Task { await standIns.delete(["small-1"]) }
    try #require(await eventually { standIns.isAskingToDelete })

    standIns.answerTheQuestionToDelete(allowing: true)

    #expect(await deleting.value == .deleted)
    #expect(await standIns.photos().count == 11)
  }

  @MainActor @Test(.waitLimit) func theDeletionFailsArgumentHasTheStandInsFailOnceAllowed()
    async throws
  {
    let standIns = try #require(try launch("--stand-ins", "small", "--deletion", "fails").standIns)
    #expect(standIns.showsTheQuestionToDelete)
    let deleting = Task { await standIns.delete(["small-1"]) }
    try #require(await eventually { standIns.isAskingToDelete })

    standIns.answerTheQuestionToDelete(allowing: true)

    guard case .failed(let reason) = await deleting.value else {
      Issue.record("The Stand-ins deleted, or the User declined")
      return
    }
    #expect(!reason.isEmpty)
    #expect(await standIns.photos().count == 12)
  }

  @MainActor @Test func theDeletionNeverAsksArgumentHasTheStandInsNeverShowTheirQuestion() throws {
    let standIns = try #require(
      try launch("--stand-ins", "small", "--deletion", "never-asks").standIns)

    #expect(!standIns.showsTheQuestionToDelete)
  }

  @MainActor @Test func theDeletionArgumentWithAnUnknownDeletionStopsTheLaunch() {
    #expect(throws: LaunchArgumentError.unknownDeletion("succeeds")) {
      try launch("--stand-ins", "small", "--deletion", "succeeds")
    }
  }

  @MainActor @Test func theDeletionArgumentWithoutADeletionStopsTheLaunch() {
    #expect(throws: LaunchArgumentError.missingDeletion) {
      try launch("--stand-ins", "small", "--deletion")
    }
  }

  @MainActor @Test func theDeletionArgumentWithoutTheStandInsStopsTheLaunch() {
    #expect(throws: LaunchArgumentError.deletionWithoutStandIns) {
      try launch("--deletion", "fails")
    }
  }

  @MainActor @Test func onTheStandInsOfTheReviewedFixtureAnEmptyStoreHoldsItsDecisions()
    async throws
  {
    let model = try launch("--stand-ins", "reviewed", "--empty-store").model

    await model.scan()

    #expect(model.reviewedPhotoGroups.count == 2)
    #expect(model.photosToDelete.count == 4)
  }

  /// As a UI test launches the app again on the store it left, where a
  /// Deletion deleted the Decisions the Fixture gave it.
  @MainActor @Test func withoutTheEmptyStoreArgumentTheStoreHoldsNoneOfTheFixturesDecisions()
    async throws
  {
    let directory = temporaryDirectory()
    _ = try launch("--stand-ins", "small", "--empty-store", storeDirectory: directory)

    _ = try launch("--stand-ins", "reviewed", storeDirectory: directory)

    #expect(try await SwiftDataStore(directory: directory).decisions() == [])
  }

  @MainActor @Test func theStandInsOfAFixtureThatChangesRightBeforeDeletingChangeThen()
    async throws
  {
    let standIns = try #require(
      try launch("--stand-ins", "reviewed-changing-before-deleting").standIns)

    let read = await standIns.photos(identifiedBy: ["favorites-and-edited-2"])

    #expect(read.map(\.isFavorite) == [true])
  }

  @MainActor @Test func theStandInsArgumentWithAnUnknownFixtureStopsTheLaunch() {
    #expect(throws: LaunchArgumentError.unknownFixture("unknown")) {
      try launch("--stand-ins", "unknown")
    }
  }

  @MainActor @Test func theStandInsArgumentWithoutAFixtureStopsTheLaunch() {
    #expect(throws: LaunchArgumentError.missingFixture) {
      try launch("--stand-ins")
    }
  }

  @MainActor @Test func theReadoutArgumentShowsTheReadout() throws {
    #expect(try launch("--readout").showsTheReadout)
  }

  @MainActor @Test(arguments: [[], ["--stand-in-analyzer"], ["--stand-ins", "small"]])
  func withoutTheReadoutArgumentTheAppShowsNoReadout(arguments: [String]) throws {
    let launch = try launch(
      arguments, library: libraryOfThreePhotos(), storeDirectory: temporaryDirectory())

    #expect(!launch.showsTheReadout)
  }

  @MainActor @Test(arguments: [["--reduce-motion"], ["--stand-ins", "small", "--reduce-motion"]])
  func theReduceMotionArgumentReducesTheMotion(arguments: [String]) throws {
    let launch = try launch(
      arguments, library: libraryOfThreePhotos(), storeDirectory: temporaryDirectory())

    #expect(launch.reducesMotion)
  }

  @MainActor @Test(arguments: [[], ["--stand-in-analyzer"], ["--stand-ins", "small"]])
  func withoutTheReduceMotionArgumentTheMotionFollowsIOS(arguments: [String]) throws {
    let launch = try launch(
      arguments, library: libraryOfThreePhotos(), storeDirectory: temporaryDirectory())

    #expect(!launch.reducesMotion)
  }

  @MainActor @Test func theEmptyStoreArgumentStartsTheAppWithAnEmptyStore() async throws {
    let directory = temporaryDirectory()
    try await SwiftDataStore(directory: directory).save([analysis(of: "kept-before")])

    _ = try launch("--empty-store", storeDirectory: directory)

    #expect(try await SwiftDataStore(directory: directory).analyses() == [])
  }

  @MainActor @Test func withoutTheEmptyStoreArgumentTheStoreKeepsItsAnalyses() async throws {
    let directory = temporaryDirectory()
    try await SwiftDataStore(directory: directory).save([analysis(of: "kept-before")])

    _ = try launch("--stand-ins", "small", storeDirectory: directory)

    #expect(
      try await SwiftDataStore(directory: directory).analyses() == [analysis(of: "kept-before")])
  }

  /// A store as a complete Scan leaves it, in a directory of its own: with
  /// an Analysis, Photo Groups and the Scan's outcome.
  private func storeAfterACompleteScan() async throws -> URL {
    let directory = temporaryDirectory()
    let store = try SwiftDataStore(directory: directory)
    try await store.save([analysis(of: "kept-before")])
    try await store.save(photoGroupsOfEveryKind)
    try await store.save(ScanOutcome.complete)
    return directory
  }

  @MainActor @Test
  func theStoreOfSpec0001ArgumentErasesTheScanOutcomeAndThePhotoGroupsAndKeepsTheAnalyses()
    async throws
  {
    let directory = try await storeAfterACompleteScan()

    _ = try launch("--stand-ins", "small", "--store-of-spec-0001", storeDirectory: directory)

    let store = try SwiftDataStore(directory: directory)
    #expect(try await store.scanOutcome() == .noneYet)
    #expect(try await store.photoGroups() == [])
    #expect(try await store.analyses() == [analysis(of: "kept-before")])
  }

  @MainActor @Test
  func withoutTheStoreOfSpec0001ArgumentTheStoreKeepsTheScanOutcomeAndThePhotoGroups()
    async throws
  {
    let directory = try await storeAfterACompleteScan()

    _ = try launch("--stand-ins", "small", storeDirectory: directory)

    let store = try SwiftDataStore(directory: directory)
    #expect(try await store.scanOutcome() == .complete)
    #expect(try await store.photoGroups() == photoGroupsOfEveryKind)
  }

  @MainActor @Test func aScanOfTheStandInsSavesItsAnalysesInTheStoreDirectory() async throws {
    let directory = temporaryDirectory()
    let model = try launch("--stand-ins", "small", "--empty-store", storeDirectory: directory).model

    await model.scan()

    #expect(try await SwiftDataStore(directory: directory).analyses().count == 12)
  }
#endif
