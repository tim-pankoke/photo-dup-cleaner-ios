// The Fixtures exist in debug builds only, and so do their tests.
#if DEBUG
  import PhotoDupCleanerCore
  import Testing

  @Test func theSmallFixtureHoldsTwelvePhotosToHandOutAndTwoHiddenOnes() {
    #expect(Fixture.small.photos.filter { !$0.isHidden }.count == 12)
    #expect(Fixture.small.photos.filter(\.isHidden).count == 2)
  }

  @Test func theLargeFixtureHoldsAHundredPhotosToHandOutAndNoHiddenOne() {
    #expect(Fixture.large.photos.filter { !$0.isHidden }.count == 100)
    #expect(Fixture.large.photos.filter(\.isHidden).isEmpty)
  }

  @Test(arguments: ["small", "large"])
  func aFixturesPhotosLieFartherApartThanTheSimilarThreshold(name: String) async throws {
    let library = InMemoryPhotoLibrary(try #require(Fixture.named(name)).photos)
    var prints: [FeaturePrint] = []
    for photo in await library.photos() {
      prints.append(
        try await StandInAnalyzer().analyze(try await library.thumbnail(of: photo)).featurePrint)
    }

    let closest = pairs(of: prints).map { $0.distance(to: $1) }.min()

    #expect(try #require(closest) > DefaultThreshold.similar)
  }

  @Test func theEmptyFixtureHoldsNoPhoto() {
    #expect(Fixture.empty.photos.isEmpty)
  }

  @Test(arguments: ["small", "large", "empty"])
  func aFixtureIsFoundByItsName(name: String) {
    #expect(Fixture.named(name)?.name == name)
  }

  @Test func noFixtureHasAnUnknownName() {
    #expect(Fixture.named("unknown") == nil)
  }
#endif
