// The Fixtures exist in debug builds only, and so do their tests.
#if DEBUG
  import PhotoDupCleanerCore
  import Testing

  @Test(arguments: ["small", "large", "empty"])
  func aFixtureWithoutFailuresHoldsEveryPhotoOnTheIPhone(name: String) throws {
    let fixture = try #require(Fixture.named(name))

    #expect(fixture.photos.allSatisfy { $0.availability == .onTheIPhone })
  }

  @Test func theSmallFixtureHoldsTwelvePhotosToHandOutAndTwoHiddenOnes() {
    #expect(Fixture.small.photos.filter { !$0.isHidden }.count == 12)
    #expect(Fixture.small.photos.filter(\.isHidden).count == 2)
  }

  @Test func theLargeFixtureHoldsAHundredPhotosToHandOutAndNoHiddenOne() {
    #expect(Fixture.large.photos.filter { !$0.isHidden }.count == 100)
    #expect(Fixture.large.photos.filter(\.isHidden).isEmpty)
  }

  @Test func theFailingAndICloudFixtureHoldsTwelvePhotosToHandOutAndNoHiddenOne() {
    #expect(Fixture.failingAndICloud.photos.filter { !$0.isHidden }.count == 12)
    #expect(Fixture.failingAndICloud.photos.filter(\.isHidden).isEmpty)
  }

  @Test func theFailingAndICloudFixtureHoldsThreePhotosOnlyInICloudOfWhichOneIsUnavailable() {
    let availability = Fixture.failingAndICloud.photos.map(\.availability)

    #expect(availability.filter { $0 == .onlyInICloud }.count == 2)
    #expect(availability.filter { $0 == .unavailable }.count == 1)
  }

  @MainActor @Test
  func aScanOfTheFailingAndICloudFixtureAnalyzesTenAndCountsTwoNotAnalyzedAndTwoFromICloud()
    async throws
  {
    let model = try model(of: Fixture.failingAndICloud.photos)

    await model.scan()

    #expect(model.scanState == .complete)
    #expect(model.photosInLibrary == 12)
    #expect(model.photosAnalyzed == 10)
    #expect(model.photosNotAnalyzed == 2)
    #expect(model.photosFetchedFromICloud == 2)
  }

  @MainActor @Test(.waitLimit)
  func aScanOfTheFailingAndICloudFixtureAtItsPaceCountsAPhotoNotAnalyzedWellBeforeItCompletes()
    async throws
  {
    let fixture = Fixture.failingAndICloud
    let (model, _) = try modelAndLibrary(of: fixture.photos, pace: fixture.pace)
    let scan = Task { await model.scan() }

    #expect(await eventually { model.photosNotAnalyzed > 0 })
    // So that a UI test sees it while the Scan runs: at most half of the
    // Photos are done.
    #expect(model.scanState == .running)
    #expect(model.photosAnalyzed + model.photosNotAnalyzed <= 6)
    model.cancel()
    await scan.value
  }

  /// The feature prints of the Fixture's Photos that can be analyzed: whose
  /// thumbnail comes with network access, and that the Stand-in analyzer can
  /// analyze.
  private func featurePrints(of fixture: Fixture) async -> [FeaturePrint] {
    let library = InMemoryPhotoLibrary(fixture.photos)
    var prints: [FeaturePrint] = []
    for photo in await library.photos() {
      if let thumbnail = try? await library.thumbnail(of: photo, networkAccessAllowed: true),
        let findings = try? await StandInAnalyzer().analyze(thumbnail)
      {
        prints.append(findings.featurePrint)
      }
    }
    return prints
  }

  @Test(arguments: [("small", 12), ("large", 100), ("failing-and-icloud", 10)])
  func aFixturesPhotosThatCanBeAnalyzedLieFartherApartThanTheSimilarThreshold(
    name: String, analyzable: Int
  ) async throws {
    let prints = await featurePrints(of: try #require(Fixture.named(name)))

    let closest = pairs(of: prints).map { $0.distance(to: $1) }.min()

    #expect(prints.count == analyzable)
    #expect(try #require(closest) > DefaultThreshold.similar)
  }

  @Test func theEmptyFixtureHoldsNoPhoto() {
    #expect(Fixture.empty.photos.isEmpty)
  }

  @Test(arguments: ["small", "large", "empty", "failing-and-icloud"])
  func aFixtureIsFoundByItsName(name: String) {
    #expect(Fixture.named(name)?.name == name)
  }

  @Test func noFixtureHasAnUnknownName() {
    #expect(Fixture.named("unknown") == nil)
  }
#endif
