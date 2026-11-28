// The Fixtures exist in debug builds only, and so do their tests.
#if DEBUG
  import PhotoDupCleanerCore
  import Testing

  @Test func theSmallFixtureHoldsTwelvePhotosToHandOutAndTwoHiddenOnes() {
    #expect(Fixture.small.photos.filter { !$0.isHidden }.count == 12)
    #expect(Fixture.small.photos.filter(\.isHidden).count == 2)
  }

  @Test func theSmallFixturesPhotosLieFartherApartThanTheSimilarThreshold() async throws {
    let library = InMemoryPhotoLibrary(Fixture.small.photos)
    var prints: [FeaturePrint] = []
    for photo in await library.photos() {
      prints.append(
        try await StandInAnalyzer().analyze(try await library.thumbnail(of: photo)).featurePrint)
    }

    let closest = prints.indices.flatMap { one in
      prints.indices.filter { $0 > one }.map { prints[one].distance(to: prints[$0]) }
    }.min()

    #expect(try #require(closest) > DefaultThreshold.similar)
  }

  @Test func theEmptyFixtureHoldsNoPhoto() {
    #expect(Fixture.empty.photos.isEmpty)
  }

  @Test(arguments: ["small", "empty"])
  func aFixtureIsFoundByItsName(name: String) {
    #expect(Fixture.named(name)?.name == name)
  }

  @Test func noFixtureHasAnUnknownName() {
    #expect(Fixture.named("large") == nil)
  }
#endif
