// The Fixtures exist in debug builds only, and so do their tests.
#if DEBUG
  import PhotoDupCleanerCore
  import Testing

  @Test(arguments: [
    "small", "large", "thousands", "empty", "limited", "copies-far-apart",
    "copies-far-apart-with-another-copy",
    "copies-far-apart-with-a-favorite", "series", "screenshots", "favorites-and-edited",
    "near-misses",
  ])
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

  @Test func theThousandsFixtureHoldsEightThousandPhotosToHandOutAndNoHiddenOne() {
    #expect(Fixture.thousands.photos.filter { !$0.isHidden }.count == 8_000)
    #expect(Fixture.thousands.photos.filter(\.isHidden).isEmpty)
  }

  @Test func theLimitedFixtureHoldsTwelvePhotosOfWhichTheUserSelectedFiveForLimitedAccess() {
    #expect(Fixture.limited.access == .limited)
    #expect(Fixture.limited.photos.count == 12)
    #expect(Fixture.limited.photos.filter(\.isHidden).isEmpty)
    #expect(
      Fixture.limited.photos.filter(\.isSelected).map(\.photo.id) == [
        "limited-1", "limited-2", "limited-3", "limited-4", "limited-5",
      ])
  }

  @Test(arguments: [
    "small", "large", "thousands", "empty", "failing-and-icloud", "copies-far-apart",
    "copies-far-apart-with-another-copy", "copies-far-apart-with-a-favorite", "series",
    "screenshots", "favorites-and-edited", "near-misses",
  ])
  func everyOtherFixtureStartsWithFullAccess(name: String) throws {
    #expect(try #require(Fixture.named(name)).access == .full)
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
  func aScanOfTheFailingAndICloudFixtureAtItsPaceHasAPhotoNotAnalyzedAmongTheFirstTwoItIsDoneWith()
    async throws
  {
    let fixture = Fixture.failingAndICloud
    let (model, _) = try modelAndLibrary(of: fixture.photos, pace: fixture.pace)
    let scan = Task { await model.scan() }

    #expect(await eventually { model.photosDone >= 2 })
    // So that a UI test that sees the running Scan at "2 of 12" or more sees
    // it count a Photo not analyzed as done.
    #expect(model.photosNotAnalyzed >= 1)
    #expect(model.scanState == .running)
    model.cancel()
    await scan.value
  }

  /// The feature prints of the Fixture's Photos that can be analyzed: whose
  /// thumbnail comes, if only with network access, and that the Stand-in
  /// analyzer can analyze.
  private func featurePrints(of fixture: Fixture) async -> [FeaturePrint] {
    let library = InMemoryPhotoLibrary(fixture.photos)
    var prints: [FeaturePrint] = []
    for photo in await library.photos() {
      if let thumbnail = try? await library.thumbnail(of: photo),
        let findings = try? await StandInAnalyzer().analyze(thumbnail.image)
      {
        prints.append(findings.featurePrint)
      }
    }
    return prints
  }

  @Test(arguments: [("small", 12), ("large", 100), ("failing-and-icloud", 10), ("limited", 12)])
  func aFixturesPhotosThatCanBeAnalyzedLieFartherApartThanTheSimilarThreshold(
    name: String, analyzable: Int
  ) async throws {
    let prints = await featurePrints(of: try #require(Fixture.named(name)))

    let closest = pairs(of: prints).map { $0.distance(to: $1) }.min()

    #expect(prints.count == analyzable)
    #expect(try #require(closest) > DefaultThreshold.similar)
  }

  @Test func theCopiesFarApartFixtureHoldsSixDifferentPhotosAndTwoCopiesOfTheSecond() {
    let photos = Fixture.copiesFarApart.photos.map(\.photo)

    #expect(photos.count == 8)
    #expect(Fixture.copiesFarApart.photos.allSatisfy { !$0.isHidden })
    let copied = photos[1]
    let copies = photos.filter { $0.id.contains("copy") }
    #expect(copies.map(\.id) == ["copies-far-apart-copy-1", "copies-far-apart-copy-2"])
    // Saved again three months and a year after the Photo copied was taken, each
    // smaller, as a messenger sends it.
    #expect(
      copies.map { $0.creationDate.timeIntervalSince(copied.creationDate) } == [
        90 * 86_400, 365 * 86_400,
      ])
    #expect(copies.allSatisfy { $0.pixelSize.width < copied.pixelSize.width })
  }

  @Test func theCopiesOfTheCopiesFarApartFixtureLieCloserThanTheDuplicateThreshold() async throws {
    let prints = await featurePrints(of: Fixture.copiesFarApart)
    let (copied, copies) = (prints[1], prints[6...])

    #expect(copies.allSatisfy { copied.distance(to: $0) < DefaultThreshold.duplicate })
    #expect(
      try #require(copies.first).distance(to: try #require(copies.last))
        < DefaultThreshold.duplicate)
  }

  @Test func theDifferentPhotosOfTheCopiesFarApartFixtureLieFartherApartThanTheSimilarThreshold()
    async throws
  {
    let prints = await featurePrints(of: Fixture.copiesFarApart)

    let closest = pairs(of: Array(prints[..<6])).map { $0.distance(to: $1) }.min()

    #expect(prints.count == 8)
    #expect(try #require(closest) > DefaultThreshold.similar)
  }

  @Test
  func theCopiesFarApartWithAnotherCopyFixtureHoldsTheCopiesFarApartFixturesPhotosAndAThirdCopy()
    throws
  {
    let photos = Fixture.copiesFarApartWithAnotherCopy.photos.map(\.photo)
    let copied = Fixture.copiesFarApart.photos[1].photo

    #expect(Array(photos.prefix(8)) == Fixture.copiesFarApart.photos.map(\.photo))
    #expect(Fixture.copiesFarApartWithAnotherCopy.photos.allSatisfy { !$0.isHidden })
    let added = try #require(photos.last)
    #expect(photos.count == 9)
    #expect(added.id == "copies-far-apart-copy-3")
    // Saved again two years after the Photo copied was taken, smaller.
    #expect(added.creationDate.timeIntervalSince(copied.creationDate) == 2 * 365 * 86_400)
    #expect(added.pixelSize == PixelSize(width: 800, height: 600))
  }

  @Test
  func theThirdCopyOfTheCopiesFarApartWithAnotherCopyFixtureLiesCloserThanTheDuplicateThreshold()
    async throws
  {
    let prints = await featurePrints(of: Fixture.copiesFarApartWithAnotherCopy)
    let (copied, copies, added) = (prints[1], prints[6..<8], try #require(prints.last))

    #expect(prints.count == 9)
    #expect(copied.distance(to: added) < DefaultThreshold.duplicate)
    #expect(copies.allSatisfy { $0.distance(to: added) < DefaultThreshold.duplicate })
    #expect(
      prints[..<6].indices.allSatisfy {
        $0 == 1 || prints[$0].distance(to: added) > DefaultThreshold.similar
      })
  }

  @Test
  func theCopiesFarApartWithAFavoriteFixtureHoldsTheCopiesFarApartFixturesPhotosTheSecondAFavorite()
  {
    let photos = Fixture.copiesFarApartWithAFavorite.photos.map(\.photo)
    let before = Fixture.copiesFarApart.photos.map(\.photo)

    #expect(photos.map(\.id) == before.map(\.id))
    #expect(photos.map(\.isFavorite) == [false, true, false, false, false, false, false, false])
    #expect(Fixture.copiesFarApartWithAFavorite.photos.allSatisfy { !$0.isHidden })
    // Marked a favorite, which leaves its modification date, and so its
    // Analysis, as they are.
    #expect(photos.map(\.modificationDate) == before.map(\.modificationDate))
    #expect(photos.map(\.pixelSize) == before.map(\.pixelSize))
    #expect(photos.allSatisfy { !$0.isEdited })
  }

  /// The feature prints of the Fixture's Photos that can be analyzed, by
  /// their identifiers.
  private func featurePrintsByPhoto(of fixture: Fixture) async -> [Photo.ID: FeaturePrint] {
    let photos = await InMemoryPhotoLibrary(fixture.photos).photos()
    let prints = await featurePrints(of: fixture)
    #expect(prints.count == photos.count, "a Photo cannot be analyzed")
    return Dictionary(uniqueKeysWithValues: zip(photos.map(\.id), prints))
  }

  /// The shots of the series Fixture's series, and the shot of the same
  /// scene a year later.
  private let shotsOfTheSeries = [
    "series-shot-1", "series-shot-2", "series-shot-3", "series-shot-4",
  ]
  private let shotAYearLater = "series-shot-a-year-later"

  @Test func theSeriesFixtureHoldsSixDifferentPhotosASeriesOfFourShotsAShotAYearLaterAndACopy()
    throws
  {
    let photos = Dictionary(
      uniqueKeysWithValues: Fixture.series.photos.map { ($0.photo.id, $0.photo) })

    #expect(photos.count == 12)
    #expect(Fixture.series.photos.allSatisfy { !$0.isHidden && !$0.photo.isScreenshot })
    let shots = try shotsOfTheSeries.map { try #require(photos[$0]) }
    #expect(
      zip(shots, shots.dropFirst()).map { $1.creationDate.timeIntervalSince($0.creationDate) } == [
        30, 30, 30,
      ])
    let later = try #require(photos[shotAYearLater])
    #expect(later.creationDate.timeIntervalSince(shots[0].creationDate) == 365 * 86_400)
    let copied = try #require(photos["series-1"])
    let copy = try #require(photos["series-copy"])
    #expect(copy.creationDate.timeIntervalSince(copied.creationDate) == 30 * 86_400)
  }

  @Test func theShotsOfTheSeriesFixtureLieBetweenTheDuplicateAndTheSimilarThresholdOfEachOther()
    async
  {
    let prints = await featurePrintsByPhoto(of: Fixture.series)
    let shots = (shotsOfTheSeries + [shotAYearLater]).compactMap { prints[$0] }

    let distances = pairs(of: shots).map { $0.distance(to: $1) }

    #expect(distances.count == 10)
    #expect(
      distances.allSatisfy { DefaultThreshold.duplicate < $0 && $0 < DefaultThreshold.similar })
  }

  @Test func theCopyOfTheSeriesFixtureLiesCloserToTheFirstPhotoThanTheDuplicateThreshold()
    async throws
  {
    let prints = await featurePrintsByPhoto(of: Fixture.series)

    let distance = prints["series-1"].flatMap { copied in prints["series-copy"].map(copied.distance)
    }

    #expect(try #require(distance) < DefaultThreshold.duplicate)
  }

  @Test func everyOtherPairOfTheSeriesFixtureLiesFartherApartThanTheSimilarThreshold()
    async throws
  {
    let prints = await featurePrintsByPhoto(of: Fixture.series)
    let close = [Set(shotsOfTheSeries + [shotAYearLater]), ["series-1", "series-copy"]]

    let closest = pairs(of: Array(prints))
      .filter { first, second in
        !close.contains { $0.contains(first.key) && $0.contains(second.key) }
      }
      .map { first, second in first.value.distance(to: second.value) }.min()

    #expect(try #require(closest) > DefaultThreshold.similar)
  }

  @Test func theScreenshotsFixtureHoldsFourDifferentPhotosACopyAndThreeScreenshots() {
    let photos = Fixture.screenshots.photos.map(\.photo)

    #expect(photos.count == 8)
    #expect(
      photos.filter(\.isScreenshot).map(\.id) == [
        "screenshots-screenshot-of-the-second", "screenshots-screen-1", "screenshots-screen-2",
      ])
    #expect(photos.filter(\.isScreenshot).allSatisfy { $0.pixelSize.height > $0.pixelSize.width })
  }

  @Test func theScreenshotsOfTheScreenshotsFixtureLieCloserToWhatTheyShowThanTheDuplicateThreshold()
    async
  {
    let prints = await featurePrintsByPhoto(of: Fixture.screenshots)
    let close = [
      ("screenshots-2", "screenshots-copy"),
      ("screenshots-2", "screenshots-screenshot-of-the-second"),
      ("screenshots-screen-1", "screenshots-screen-2"),
    ]

    let distances = close.compactMap { first, second in
      prints[first].flatMap { featurePrint in prints[second].map(featurePrint.distance) }
    }

    #expect(distances.count == 3)
    #expect(distances.allSatisfy { $0 < DefaultThreshold.duplicate })
  }

  /// The Photos of the favorites-and-edited Fixture by their identifiers.
  private func favoritesAndEdited() -> [Photo.ID: Photo] {
    Dictionary(
      uniqueKeysWithValues: Fixture.favoritesAndEdited.photos.map { ($0.photo.id, $0.photo) })
  }

  /// The first Photo of the favorites-and-edited Fixture and its two copies,
  /// in creation order; the second Photo and its two copies, in creation
  /// order; and its series of three shots.
  private let copiesOfTheFirst = [
    "favorites-and-edited-1", "favorites-and-edited-favorite-copy",
    "favorites-and-edited-smaller-favorite-copy",
  ]
  private let copiesOfTheSecond = [
    "favorites-and-edited-2", "favorites-and-edited-edited", "favorites-and-edited-favorite",
  ]
  private let shotsOfTheEditedSeries = [
    "favorites-and-edited-shot-1", "favorites-and-edited-shot-2", "favorites-and-edited-shot-3",
  ]

  @Test
  func theFavoritesAndEditedFixtureHoldsSixDifferentPhotosTwoFavoriteCopiesAndASeries() throws {
    let photos = favoritesAndEdited()

    #expect(photos.count == 13)
    #expect(Fixture.favoritesAndEdited.photos.allSatisfy { !$0.isHidden && !$0.photo.isScreenshot })
    let (first, favoriteCopy, smallerFavoriteCopy) = try (
      #require(photos[copiesOfTheFirst[0]]), #require(photos[copiesOfTheFirst[1]]),
      #require(photos[copiesOfTheFirst[2]])
    )
    // Saved again a day and two days after the first Photo was taken.
    #expect(favoriteCopy.creationDate.timeIntervalSince(first.creationDate) == 86_400)
    #expect(smallerFavoriteCopy.creationDate.timeIntervalSince(first.creationDate) == 2 * 86_400)
    #expect(!first.isFavorite)
    #expect([favoriteCopy, smallerFavoriteCopy].allSatisfy { $0.isFavorite && !$0.isEdited })
    #expect(favoriteCopy.pixelSize == first.pixelSize)
    #expect(smallerFavoriteCopy.pixelSize == PixelSize(width: 2016, height: 1512))
    let (copied, edited, favorite) = try (
      #require(photos[copiesOfTheSecond[0]]), #require(photos[copiesOfTheSecond[1]]),
      #require(photos[copiesOfTheSecond[2]])
    )
    // Saved again a week and a month after the second Photo was taken.
    #expect(edited.creationDate.timeIntervalSince(copied.creationDate) == 7 * 86_400)
    #expect(favorite.creationDate.timeIntervalSince(copied.creationDate) == 30 * 86_400)
    #expect(edited.isEdited && !edited.isFavorite)
    #expect(edited.modificationDate > edited.creationDate)
    #expect(favorite.isFavorite && !favorite.isEdited)
    #expect(edited.pixelSize == copied.pixelSize)
    #expect(favorite.pixelSize.width < copied.pixelSize.width)
    let shots = try shotsOfTheEditedSeries.map { try #require(photos[$0]) }
    #expect(
      zip(shots, shots.dropFirst()).map { $1.creationDate.timeIntervalSince($0.creationDate) } == [
        30, 30,
      ])
    #expect(shots.map(\.isEdited) == [false, false, true])
    #expect(shots.allSatisfy { !$0.isFavorite })
    // Only the Photos named are a favorite or edited.
    #expect(
      Set(photos.values.filter(\.isFavorite).map(\.id)) == [
        copiesOfTheFirst[1], copiesOfTheFirst[2], copiesOfTheSecond[2],
      ])
    #expect(
      Set(photos.values.filter(\.isEdited).map(\.id)) == [
        copiesOfTheSecond[1], shotsOfTheEditedSeries[2],
      ])
  }

  @Test(arguments: [copiesOfTheFirst, copiesOfTheSecond])
  func theCopiesOfTheFavoritesAndEditedFixtureLieCloserThanTheDuplicateThreshold(
    _ photoAndCopies: [Photo.ID]
  ) async {
    let prints = await featurePrintsByPhoto(of: Fixture.favoritesAndEdited)
    let copies = photoAndCopies.compactMap { prints[$0] }

    let distances = pairs(of: copies).map { $0.distance(to: $1) }

    #expect(distances.count == 3)
    #expect(distances.allSatisfy { $0 < DefaultThreshold.duplicate })
  }

  @Test func theShotsOfTheFavoritesAndEditedFixtureLieBetweenTheDuplicateAndTheSimilarThreshold()
    async
  {
    let prints = await featurePrintsByPhoto(of: Fixture.favoritesAndEdited)
    let shots = shotsOfTheEditedSeries.compactMap { prints[$0] }

    let distances = pairs(of: shots).map { $0.distance(to: $1) }

    #expect(distances.count == 3)
    #expect(
      distances.allSatisfy { DefaultThreshold.duplicate < $0 && $0 < DefaultThreshold.similar })
  }

  @Test func everyOtherPairOfTheFavoritesAndEditedFixtureLiesFartherApartThanTheSimilarThreshold()
    async throws
  {
    let prints = await featurePrintsByPhoto(of: Fixture.favoritesAndEdited)
    let close = [Set(copiesOfTheFirst), Set(copiesOfTheSecond), Set(shotsOfTheEditedSeries)]

    let closest = pairs(of: Array(prints))
      .filter { first, second in
        !close.contains { $0.contains(first.key) && $0.contains(second.key) }
      }
      .map { first, second in first.value.distance(to: second.value) }.min()

    #expect(prints.count == 13)
    #expect(try #require(closest) > DefaultThreshold.similar)
  }

  /// The shots of the near-misses Fixture's series, and the shot after the
  /// camera moved.
  private let shotsOfTheNearMissesSeries = [
    "near-misses-shot-1", "near-misses-shot-2", "near-misses-shot-3", "near-misses-shot-4",
  ]
  private let shotAfterTheCameraMoved = "near-misses-shot-after-the-camera-moved"

  @Test func theNearMissesFixtureHoldsFourDifferentPhotosAndASeriesOfFourShotsAndAFifth() throws {
    let photos = Dictionary(
      uniqueKeysWithValues: Fixture.nearMisses.photos.map { ($0.photo.id, $0.photo) })

    #expect(photos.count == 9)
    #expect(Fixture.nearMisses.photos.allSatisfy { !$0.isHidden && !$0.photo.isScreenshot })
    let shots = try (shotsOfTheNearMissesSeries + [shotAfterTheCameraMoved]).map {
      try #require(photos[$0])
    }
    #expect(
      zip(shots, shots.dropFirst()).map { $1.creationDate.timeIntervalSince($0.creationDate) } == [
        30, 30, 30, 30,
      ])
    // Ten minutes after the second Photo, and fifty before the third.
    let (second, third) = try (#require(photos["near-misses-2"]), #require(photos["near-misses-3"]))
    #expect(shots[0].creationDate.timeIntervalSince(second.creationDate) == 600)
    #expect(third.creationDate.timeIntervalSince(shots[0].creationDate) == 3_000)
  }

  @Test func theFourShotsOfTheNearMissesFixtureLieBetweenTheDuplicateAndTheSimilarThreshold()
    async
  {
    let prints = await featurePrintsByPhoto(of: Fixture.nearMisses)
    let shots = shotsOfTheNearMissesSeries.compactMap { prints[$0] }

    let distances = pairs(of: shots).map { $0.distance(to: $1) }

    #expect(distances.count == 6)
    #expect(
      distances.allSatisfy { DefaultThreshold.duplicate < $0 && $0 < DefaultThreshold.similar })
  }

  /// Each lies more than 0.05 inside the band, so that a slider moved to 0.7
  /// joins them, and the Stand-in analyzer's rendering on the simulator,
  /// which differs from the Mac's by a hair, keeps them apart at 0.5.
  @Test func theShotAfterTheCameraMovedLiesWellWithinTheBandOfTheNearMissesFromEachOtherShot()
    async throws
  {
    let prints = await featurePrintsByPhoto(of: Fixture.nearMisses)
    let moved = try #require(prints[shotAfterTheCameraMoved])

    let distances = shotsOfTheNearMissesSeries.compactMap { prints[$0]?.distance(to: moved) }

    #expect(distances.count == 4)
    #expect(distances.allSatisfy { 0.55 < $0 && $0 < 0.65 })
  }

  @Test func everyOtherPairOfTheNearMissesFixtureLiesFartherApartThanTheSimilarThreshold()
    async throws
  {
    let prints = await featurePrintsByPhoto(of: Fixture.nearMisses)
    let close = Set(shotsOfTheNearMissesSeries + [shotAfterTheCameraMoved])

    let closest = pairs(of: Array(prints))
      .filter { first, second in !(close.contains(first.key) && close.contains(second.key)) }
      .map { first, second in first.value.distance(to: second.value) }.min()

    #expect(prints.count == 9)
    #expect(try #require(closest) > DefaultThreshold.similar)
  }

  @Test func theEmptyFixtureHoldsNoPhoto() {
    #expect(Fixture.empty.photos.isEmpty)
  }

  @Test(arguments: [
    "small", "large", "thousands", "empty", "failing-and-icloud", "limited", "copies-far-apart",
    "copies-far-apart-with-another-copy", "copies-far-apart-with-a-favorite", "series",
    "screenshots", "favorites-and-edited", "near-misses",
  ])
  func aFixtureIsFoundByItsName(name: String) {
    #expect(Fixture.named(name)?.name == name)
  }

  @Test func noFixtureHasAnUnknownName() {
    #expect(Fixture.named("unknown") == nil)
  }
#endif
