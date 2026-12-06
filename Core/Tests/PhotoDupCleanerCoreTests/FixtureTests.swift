// The Fixtures exist in debug builds only, and so do their tests.
#if DEBUG
  import PhotoDupCleanerCore
  import Testing

  @Test(arguments: [
    "small", "large", "thousands", "empty", "limited", "copies-far-apart",
    "copies-far-apart-with-another-copy", "copies-far-apart-with-a-favorite", "series",
    "series-changing-while-away", "series-with-a-chain", "screenshots", "favorites-and-edited",
    "reviewed", "reviewed-changing-before-deleting", "reviewed-all-changing-before-deleting",
    "reviewed-once-deleted", "reviewed-with-a-new-photo", "reviewed-with-sizes",
    "reviewed-with-some-sizes", "many-reviewed",
    "series-less-the-copy", "many-photo-groups", "thousand-copies", "photo-groups-of-many-sizes",
    "photo-groups-of-many-sizes-changing-while-away",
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
    "copies-far-apart-with-another-copy", "copies-far-apart-with-a-favorite",
    "copies-far-apart-offline", "series", "series-changing-while-away", "series-with-a-chain",
    "screenshots", "favorites-and-edited", "reviewed", "reviewed-changing-before-deleting",
    "reviewed-all-changing-before-deleting", "reviewed-once-deleted", "reviewed-with-a-new-photo",
    "reviewed-with-sizes", "reviewed-with-some-sizes", "many-reviewed",
    "series-less-the-copy", "many-photo-groups", "thousand-copies", "photo-groups-of-many-sizes",
    "photo-groups-of-many-sizes-changing-while-away",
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
  func aScanOfTheFailingAndICloudFixtureAnalyzesTenAndCountsTwoNotAnalyzed() async throws {
    let model = try model(of: Fixture.failingAndICloud.photos)

    await model.scan()

    #expect(model.scanState == .complete)
    #expect(model.photosInLibrary == 12)
    #expect(model.photosAnalyzed == 10)
    #expect(model.photosNotAnalyzed == 2)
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
  func aFixturesPhotosThatCanBeAnalyzedLieFartherApartThanTheLoosestSimilarityThreshold(
    name: String, analyzable: Int
  ) async throws {
    let prints = await featurePrints(of: try #require(Fixture.named(name)))

    let closest = pairs(of: prints).map { $0.distance(to: $1) }.min()

    #expect(prints.count == analyzable)
    #expect(try #require(closest) > DefaultThreshold.loosestSimilarity)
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

  @Test func theCopiesOfTheCopiesFarApartFixtureLieCloserThanTheCopyThreshold() async throws {
    let prints = await featurePrints(of: Fixture.copiesFarApart)
    let (copied, copies) = (prints[1], prints[6...])

    #expect(copies.allSatisfy { copied.distance(to: $0) < DefaultThreshold.copy })
    #expect(
      try #require(copies.first).distance(to: try #require(copies.last))
        < DefaultThreshold.copy)
  }

  @Test
  func
    theDifferentPhotosOfTheCopiesFarApartFixtureLieFartherApartThanTheLoosestSimilarityThreshold()
    async throws
  {
    let prints = await featurePrints(of: Fixture.copiesFarApart)

    let closest = pairs(of: Array(prints[..<6])).map { $0.distance(to: $1) }.min()

    #expect(prints.count == 8)
    #expect(try #require(closest) > DefaultThreshold.loosestSimilarity)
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
  func theThirdCopyOfTheCopiesFarApartWithAnotherCopyFixtureLiesCloserThanTheCopyThreshold()
    async throws
  {
    let prints = await featurePrints(of: Fixture.copiesFarApartWithAnotherCopy)
    let (copied, copies, added) = (prints[1], prints[6..<8], try #require(prints.last))

    #expect(prints.count == 9)
    #expect(copied.distance(to: added) < DefaultThreshold.copy)
    #expect(copies.allSatisfy { $0.distance(to: added) < DefaultThreshold.copy })
    #expect(
      prints[..<6].indices.allSatisfy {
        $0 == 1 || prints[$0].distance(to: added) > DefaultThreshold.loosestSimilarity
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

  @Test
  func theCopiesFarApartOfflineFixtureHoldsTheCopiesFarApartFixturesPhotosTheNewestWithoutOriginal()
  {
    let photos = Fixture.copiesFarApartOffline.photos

    #expect(photos.map(\.photo) == Fixture.copiesFarApart.photos.map(\.photo))
    #expect(photos.allSatisfy { !$0.isHidden })
    #expect(
      photos.map(\.availability) == Array(repeating: .onTheIPhone, count: 7) + [
        .originalUnavailable
      ])
    #expect(photos.last?.photo.id == "copies-far-apart-copy-2")
  }

  /// Every thumbnail comes, so that the full-screen view opens on the copy
  /// whose Original does not.
  @MainActor @Test
  func aScanOfTheCopiesFarApartOfflineFixtureAnalyzesEveryPhotoAndGroupsTheSecondWithItsCopies()
    async throws
  {
    let model = try model(of: Fixture.copiesFarApartOffline.photos)

    await model.scan()

    #expect(model.photosAnalyzed == 8)
    #expect(
      model.photoGroups.map(\.id) == [
        ["copies-far-apart-copy-2", "copies-far-apart-copy-1", "copies-far-apart-2"]
      ])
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

  @Test(
    arguments: Fixture.all.filter {
      ![
        "series-changing-while-away", "copies-far-apart-gaining-a-copy-while-away",
        "photo-groups-of-many-sizes-changing-while-away",
      ].contains($0.name)
    }.map(\.name))
  func everyOtherFixtureHoldsTheSamePhotosOnceTheAppLeft(name: String) throws {
    #expect(try #require(Fixture.named(name)).photosWhileAway == nil)
  }

  @Test func theSeriesChangingWhileAwayFixtureHoldsTheSeriesFixturesPhotosUntilTheAppLeaves() {
    #expect(
      Fixture.seriesChangingWhileAway.photos.map(\.photo) == Fixture.series.photos.map(\.photo))
  }

  @Test
  func onceTheAppLeftTheSeriesChangingWhileAwayFixtureHoldsTheSeriesLessTheCopyAndTheSecondShot() {
    let gone: Set = ["series-copy", "series-shot-2"]

    #expect(
      Fixture.seriesChangingWhileAway.photosWhileAway?.map(\.photo)
        == Fixture.series.photos.map(\.photo).filter { !gone.contains($0.id) })
  }

  /// As the screens show it on a return to the foreground: the Photo Group
  /// of the first Photo and its copy is gone, and the series' Photo Group
  /// holds three shots.
  @MainActor @Test(.waitLimit)
  func onItsReturnToTheForegroundTheSeriesChangingWhileAwayFixtureLeavesOnePhotoGroupOfThreeShots()
    async throws
  {
    let library = InMemoryPhotoLibrary(fixture: .seriesChangingWhileAway)
    let model = LibraryModel(
      library: library, analyzer: StandInAnalyzer(), store: try SwiftDataStore())
    await model.open()
    await model.scan()
    try #require(model.photoGroups.map(\.id) == seriesPhotoGroups)

    model.leaveTheForeground()
    library.appLeftTheForeground()
    await model.open()

    #expect(model.photoGroups.map(\.id) == [["series-shot-4", "series-shot-3", "series-shot-1"]])
  }

  @Test
  func theFixtureGainingACopyWhileAwayHoldsTheCopiesFarApartFixturesPhotosUntilTheAppLeaves() {
    let fixture = Fixture.copiesFarApartGainingACopyWhileAway

    #expect(fixture.photos.map(\.photo) == Fixture.copiesFarApart.photos.map(\.photo))
    #expect(fixture.pace == Fixture.copiesFarApart.pace)
  }

  @Test
  func onceTheAppLeftTheFixtureGainingACopyWhileAwayHoldsTheThirdCopyToo() {
    #expect(
      Fixture.copiesFarApartGainingACopyWhileAway.photosWhileAway?.map(\.photo)
        == Fixture.copiesFarApartWithAnotherCopy.photos.map(\.photo))
  }

  /// As the screens show it on a return to the foreground after a complete
  /// Scan: the Check adds the third copy to the Photo Group.
  @MainActor @Test(.waitLimit)
  func onItsReturnToTheForegroundTheFixtureGainingACopyWhileAwayLeavesOnePhotoGroupOfFour()
    async throws
  {
    let fixture = Fixture.copiesFarApartGainingACopyWhileAway
    let library = InMemoryPhotoLibrary(
      fixture.photos, changingWhileTheAppIsAwayTo: fixture.photosWhileAway)
    let model = LibraryModel(
      library: library, analyzer: StandInAnalyzer(), store: try SwiftDataStore())
    await model.open()
    await model.scan()
    try #require(model.photoGroups.map(\.id) == [copiesFarApart])

    model.leaveTheForeground()
    library.appLeftTheForeground()
    await model.open()

    #expect(model.photoGroups.map(\.id) == [copiesFarApartWithAnotherCopy])
  }

  @Test
  func theShotsOfTheSeriesFixtureLieBetweenTheCopyAndTheDefaultSimilarityThresholdOfEachOther()
    async
  {
    let prints = await featurePrintsByPhoto(of: Fixture.series)
    let shots = (shotsOfTheSeries + [shotAYearLater]).compactMap { prints[$0] }

    let distances = pairs(of: shots).map { $0.distance(to: $1) }

    #expect(distances.count == 10)
    #expect(
      distances.allSatisfy { DefaultThreshold.copy < $0 && $0 < DefaultThreshold.similarity })
  }

  /// The Distances that the doc comment of `Fixture.series` gives, on which
  /// the unit tests and the UI tests of the similarity threshold rely.
  @Test func theShotsOfTheSeriesFixtureLieAsFarApartAsItsDocCommentSays()
    async throws
  {
    let prints = await featurePrintsByPhoto(of: Fixture.series)
    let second = try #require(prints["series-shot-2"])
    let others = shotsOfTheSeries.filter { $0 != "series-shot-2" }.compactMap { prints[$0] }

    #expect(others.count == 3)
    #expect(others.allSatisfy { (0.14...0.17).contains($0.distance(to: second)) })
    #expect(pairs(of: others).allSatisfy { (0.105...0.13).contains($0.distance(to: $1)) })
  }

  @Test func theCopyOfTheSeriesFixtureLiesCloserToTheFirstPhotoThanTheCopyThreshold()
    async throws
  {
    let prints = await featurePrintsByPhoto(of: Fixture.series)

    let distance = prints["series-1"].flatMap { copied in prints["series-copy"].map(copied.distance)
    }

    #expect(try #require(distance) < DefaultThreshold.copy)
  }

  @Test func everyOtherPairOfTheSeriesFixtureLiesFartherApartThanTheLoosestSimilarityThreshold()
    async throws
  {
    let prints = await featurePrintsByPhoto(of: Fixture.series)
    let close = [Set(shotsOfTheSeries + [shotAYearLater]), ["series-1", "series-copy"]]

    let closest = pairs(of: Array(prints))
      .filter { first, second in
        !close.contains { $0.contains(first.key) && $0.contains(second.key) }
      }
      .map { first, second in first.value.distance(to: second.value) }.min()

    #expect(try #require(closest) > DefaultThreshold.loosestSimilarity)
  }

  /// The shots of the series-with-a-chain Fixture, in creation order.
  private let shotsOfTheChain = (1...5).map { "series-with-a-chain-shot-\($0)" }

  @Test func theSeriesWithAChainFixtureHoldsThreeDifferentPhotosAndASeriesOfFiveShots() throws {
    let photos = Dictionary(
      uniqueKeysWithValues: Fixture.seriesWithAChain.photos.map { ($0.photo.id, $0.photo) })

    #expect(photos.count == 8)
    #expect(Fixture.seriesWithAChain.photos.allSatisfy { !$0.isHidden && !$0.photo.isScreenshot })
    let shots = try shotsOfTheChain.map { try #require(photos[$0]) }
    #expect(
      zip(shots, shots.dropFirst()).map { $1.creationDate.timeIntervalSince($0.creationDate) } == [
        20, 20, 20, 20,
      ])
    let second = try #require(photos["series-with-a-chain-2"])
    #expect(shots[0].creationDate.timeIntervalSince(second.creationDate) == 600)
  }

  /// The Distances that the doc comment of `Fixture.seriesWithAChain` gives,
  /// on which the unit tests and the UI tests of the chain rely.
  @Test func theShotsOfTheSeriesWithAChainFixtureLieAsFarApartAsItsDocCommentSays() async throws {
    let prints = await featurePrintsByPhoto(of: Fixture.seriesWithAChain)
    let shots = shotsOfTheChain.compactMap { prints[$0] }
    try #require(shots.count == 5)
    func distance(_ first: Int, _ second: Int) -> Distance {
      shots[first - 1].distance(to: shots[second - 1])
    }

    #expect((1...4).allSatisfy { distance($0, $0 + 1) < 0.17 })
    #expect([(1, 2), (1, 3), (2, 3)].allSatisfy { distance($0, $1) < 0.15 })
    #expect([(1, 4), (2, 4)].allSatisfy { distance($0, $1) > DefaultThreshold.similarity })
    #expect(distance(1, 4) > DefaultThreshold.loosestSimilarity)
    #expect(
      [(1, 5), (2, 5), (3, 5)].allSatisfy { distance($0, $1) > DefaultThreshold.similarity })
  }

  @Test
  func everyOtherPairOfTheSeriesWithAChainFixtureLiesFartherApartThanTheLoosestSimilarityThreshold()
    async throws
  {
    let prints = await featurePrintsByPhoto(of: Fixture.seriesWithAChain)
    let shots = Set(shotsOfTheChain)

    let closest = pairs(of: Array(prints))
      .filter { first, second in !(shots.contains(first.key) && shots.contains(second.key)) }
      .map { first, second in first.value.distance(to: second.value) }.min()

    #expect(prints.count == 8)
    #expect(try #require(closest) > DefaultThreshold.loosestSimilarity)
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

  @Test func theScreenshotsOfTheScreenshotsFixtureLieCloserToWhatTheyShowThanTheCopyThreshold()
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
    #expect(distances.allSatisfy { $0 < DefaultThreshold.copy })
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
  func theCopiesOfTheFavoritesAndEditedFixtureLieCloserThanTheCopyThreshold(
    _ photoAndCopies: [Photo.ID]
  ) async {
    let prints = await featurePrintsByPhoto(of: Fixture.favoritesAndEdited)
    let copies = photoAndCopies.compactMap { prints[$0] }

    let distances = pairs(of: copies).map { $0.distance(to: $1) }

    #expect(distances.count == 3)
    #expect(distances.allSatisfy { $0 < DefaultThreshold.copy })
  }

  @Test
  func theShotsOfTheFavoritesAndEditedFixtureLieBetweenTheCopyAndTheDefaultSimilarityThreshold()
    async
  {
    let prints = await featurePrintsByPhoto(of: Fixture.favoritesAndEdited)
    let shots = shotsOfTheEditedSeries.compactMap { prints[$0] }

    let distances = pairs(of: shots).map { $0.distance(to: $1) }

    #expect(distances.count == 3)
    #expect(
      distances.allSatisfy { DefaultThreshold.copy < $0 && $0 < DefaultThreshold.similarity })
  }

  @Test
  func
    everyOtherPairOfTheFavoritesAndEditedFixtureLiesFartherApartThanTheLoosestSimilarityThreshold()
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
    #expect(try #require(closest) > DefaultThreshold.loosestSimilarity)
  }

  // The reviewed Fixtures, for deleting (spec 0002, Deletion).

  private let reviewedFixtures = [
    Fixture.reviewed, .reviewedChangingBeforeDeleting, .reviewedAllChangingBeforeDeleting,
    .reviewedWithSizes, .reviewedWithSomeSizes,
  ]

  @Test(arguments: reviewedFixtures)
  func aReviewedFixtureHoldsTheFavoritesAndEditedPhotosAndTwoReviewedDecisions(
    _ fixture: Fixture
  ) {
    #expect(fixture.photos.map(\.photo) == Fixture.favoritesAndEdited.photos.map(\.photo))
    #expect(
      fixture.decisions.map(\.photoIDs) == [
        Set(favoritesAndEditedPhotoGroups[0]), Set(favoritesAndEditedPhotoGroups[2]),
      ])
    #expect(
      fixture.decisions.map(\.keepers) == [
        ["favorites-and-edited-favorite"], ["favorites-and-edited-shot-3"],
      ])
    #expect(fixture.decisions.allSatisfy { $0.isReviewed })
    #expect(fixture.decisions == Fixture.reviewed.decisions)
  }

  /// With when each Photo was last modified as the User reviewed it.
  @MainActor @Test func theReviewedFixturesDecisionsAreThoseDoneMakesOnItsPhotoGroups()
    async throws
  {
    let store = try SwiftDataStore()
    let model = LibraryModel(
      library: InMemoryPhotoLibrary(Fixture.favoritesAndEdited.photos),
      analyzer: StandInAnalyzer(), store: store)
    await model.scan()

    await model.confirm(favoritesAndEditedPhotoGroups[0])
    await model.confirm(favoritesAndEditedPhotoGroups[2])

    #expect(try await Set(store.decisions()) == Set(Fixture.reviewed.decisions))
  }

  @Test(
    arguments: Fixture.all.map(\.name).filter {
      !(reviewedFixtures + [.reviewedWithANewPhoto, .manyReviewed, .manyPhotoGroups]).map(\.name)
        .contains($0)
    })
  func everyOtherFixtureHoldsNoDecisionAndTheSamePhotosRightBeforeDeleting(name: String) throws {
    let fixture = try #require(Fixture.named(name))

    #expect(fixture.decisions.isEmpty)
    #expect(fixture.photosBeforeDeleting == nil)
  }

  // The many-reviewed Fixture, for the Delete button pinned under more
  // reviewed Photo Groups than the screen holds (spec 0003, Reviewed).

  /// Its eight Photos, an hour apart, and the copy of each, by the number of
  /// the Photo, from 1.
  private let manyReviewedPhotos = (1...8).map { "many-reviewed-\($0)" }
  private let manyReviewedCopies = (1...8).map { "many-reviewed-copy-\($0)" }

  @Test func theManyReviewedFixtureHoldsEightDifferentPhotosAndASmallerCopyOfEachAWeekLater() {
    let photos = Fixture.manyReviewed.photos.map(\.photo)

    #expect(photos.map(\.id) == manyReviewedPhotos + manyReviewedCopies)
    #expect(Fixture.manyReviewed.photos.allSatisfy { !$0.isHidden })
    let (photosCopied, copies) = (photos[..<8], photos[8...])
    #expect(
      zip(photosCopied, photosCopied.dropFirst()).allSatisfy {
        $1.creationDate.timeIntervalSince($0.creationDate) == 3_600
      })
    #expect(
      zip(photosCopied, copies).allSatisfy {
        $1.creationDate.timeIntervalSince($0.creationDate) == 7 * 86_400
          && $1.pixelSize.width < $0.pixelSize.width
      })
    #expect(photos.allSatisfy { !$0.isFavorite && !$0.isEdited && !$0.isScreenshot })
  }

  /// Eight Photo Groups, newest first by their copies, each of its copy and
  /// its Photo, all reviewed: a Deletion deletes the eight copies.
  @MainActor @Test
  func aScanOfTheManyReviewedFixtureFindsEightReviewedPhotoGroupsOfAPhotoAndItsCopy()
    async throws
  {
    let fixture = Fixture.manyReviewed
    let model = LibraryModel(
      library: InMemoryPhotoLibrary(fixture.photos), analyzer: StandInAnalyzer(),
      store: try SwiftDataStore(holding: fixture.decisions))

    await model.scan()

    let newestFirst = Array((0..<8).reversed())
    #expect(
      model.photoGroups.map { $0.photos.map(\.id) }
        == newestFirst.map { [manyReviewedCopies[$0], manyReviewedPhotos[$0]] })
    #expect(model.photoGroupsToReview.isEmpty)
    #expect(model.reviewedPhotoGroups.count == 8)
    #expect(model.photosToDelete.map(\.id) == newestFirst.map { manyReviewedCopies[$0] })
  }

  /// With when each Photo was last modified as the User reviewed it, keeping
  /// the Photo, its Suggestion's Keeper, and not its smaller copy.
  @MainActor @Test func theManyReviewedFixturesDecisionsAreThoseDoneMakesOnItsPhotoGroups()
    async throws
  {
    let store = try SwiftDataStore()
    let model = LibraryModel(
      library: InMemoryPhotoLibrary(Fixture.manyReviewed.photos), analyzer: StandInAnalyzer(),
      store: store)
    await model.scan()

    for photoGroup in model.photoGroups {
      await model.confirm(photoGroup.id)
    }

    #expect(try await Set(store.decisions()) == Set(Fixture.manyReviewed.decisions))
  }

  @Test func theReviewedWithSizesFixtureKnowsTheSizeOfEveryPhoto() {
    #expect(Fixture.reviewedWithSizes.photos.allSatisfy { $0.size != nil })
  }

  @Test func theReviewedWithSomeSizesFixtureKnowsTheSizesOfAllButTwoPhotosToDelete() {
    #expect(
      Fixture.reviewedWithSomeSizes.photos.filter { $0.size == nil }.map(\.photo.id) == [
        "favorites-and-edited-edited", "favorites-and-edited-shot-2",
      ])
  }

  /// As PhotoKit before iOS 27.
  @Test(
    arguments: Fixture.all.map(\.name).filter {
      !["reviewed-with-sizes", "reviewed-with-some-sizes"].contains($0)
    })
  func everyOtherFixtureKnowsNoSize(name: String) throws {
    #expect(try #require(Fixture.named(name)).photos.allSatisfy { $0.size == nil })
  }

  @Test func theReviewedFixtureHoldsTheSamePhotosRightBeforeDeleting() {
    #expect(Fixture.reviewed.photosBeforeDeleting == nil)
  }

  @Test func rightBeforeDeletingTheReviewedChangingFixtureHoldsItsSecondPhotoAsAFavorite()
    throws
  {
    let before = try #require(Fixture.reviewedChangingBeforeDeleting.photosBeforeDeleting)
    let second = "favorites-and-edited-2"

    #expect(before.map(\.photo.id) == Fixture.reviewed.photos.map(\.photo.id))
    #expect(before.filter(\.photo.isFavorite).map(\.photo.id).contains(second))
    #expect(
      before.filter { $0.photo.id != second }.map(\.photo)
        == Fixture.reviewed.photos.filter { $0.photo.id != second }.map(\.photo))
  }

  @Test func rightBeforeDeletingTheReviewedAllChangingFixtureHoldsThatLessTheFirstShot() throws {
    let before = try #require(Fixture.reviewedAllChangingBeforeDeleting.photosBeforeDeleting)
    let changing = try #require(Fixture.reviewedChangingBeforeDeleting.photosBeforeDeleting)

    #expect(
      before.map(\.photo)
        == changing.map(\.photo).filter { $0.id != "favorites-and-edited-shot-1" })
  }

  @Test func theReviewedOnceDeletedFixtureHoldsTheReviewedPhotosLessTheFourADeletionDeletes() {
    let deleted: Set = [
      "favorites-and-edited-2", "favorites-and-edited-edited", "favorites-and-edited-shot-1",
      "favorites-and-edited-shot-2",
    ]

    #expect(
      Fixture.reviewedOnceDeleted.photos.map(\.photo)
        == Fixture.reviewed.photos.map(\.photo).filter { !deleted.contains($0.id) })
  }

  @Test func theReviewedWithANewPhotoFixtureHoldsTheReviewedPhotosAndANewPhotoNewerThanEach()
    throws
  {
    let photos = Fixture.reviewedWithANewPhoto.photos
    let new = try #require(photos.last?.photo)

    #expect(photos.dropLast().map(\.photo) == Fixture.reviewed.photos.map(\.photo))
    #expect(new.id == "reviewed-new-photo")
    #expect(Fixture.reviewed.photos.allSatisfy { $0.photo.creationDate < new.creationDate })
    #expect(!new.isFavorite && !new.isEdited && !new.isScreenshot)
    #expect(photos.allSatisfy { !$0.isHidden })
  }

  /// So that the first Scan of it shows the reviewed Photo Groups, also where
  /// it is held before the new Photo and cancelled; right before deleting,
  /// it holds the same Photos.
  @Test func theReviewedWithANewPhotoFixtureHoldsTheReviewedFixturesDecisions() {
    #expect(Fixture.reviewedWithANewPhoto.decisions == Fixture.reviewed.decisions)
    #expect(Fixture.reviewedWithANewPhoto.photosBeforeDeleting == nil)
  }

  /// So that a Scan groups it into no Photo Group, at any similarity
  /// threshold.
  @Test func theNewPhotoOfTheReviewedWithANewPhotoFixtureLiesFartherThanTheLoosestThreshold()
    async throws
  {
    let prints = await featurePrintsByPhoto(of: Fixture.reviewedWithANewPhoto)
    let new = try #require(prints["reviewed-new-photo"])

    let closest = prints.filter { $0.key != "reviewed-new-photo" }.values
      .map { new.distance(to: $0) }.min()

    #expect(prints.count == 14)
    #expect(try #require(closest) > DefaultThreshold.loosestSimilarity)
  }

  /// As the doc comment of `Fixture.reviewed` says, on a store that holds its
  /// Decisions, as the app's does once launched on it with an empty store.
  @MainActor @Test
  func aScanOfTheReviewedFixtureShowsTwoReviewedPhotoGroupsOfWhichADeletionDeletesFour()
    async throws
  {
    let fixture = Fixture.reviewed
    let model = LibraryModel(
      library: InMemoryPhotoLibrary(fixture.photos), analyzer: StandInAnalyzer(),
      store: try SwiftDataStore(holding: fixture.decisions))

    await model.scan()

    #expect(model.photoGroupsToReview.map(\.id) == [favoritesAndEditedPhotoGroups[1]])
    #expect(
      model.reviewedPhotoGroups.map(\.id) == [
        favoritesAndEditedPhotoGroups[0], favoritesAndEditedPhotoGroups[2],
      ])
    #expect(
      model.photosToDelete.map(\.id) == [
        "favorites-and-edited-edited", "favorites-and-edited-2", "favorites-and-edited-shot-2",
        "favorites-and-edited-shot-1",
      ])
    #expect(model.photosStaying == 2)
  }

  // The Fixtures of spec 0004, for the number of Photo Groups on each tab,
  // and for a list that scrolls while the app works.

  @Test func theSeriesLessTheCopyFixtureHoldsTheSeriesFixturesPhotosLessTheCopyOfTheFirst() {
    #expect(
      Fixture.seriesLessTheCopy.photos.map(\.photo)
        == Fixture.series.photos.map(\.photo).filter { $0.id != "series-copy" })
    #expect(Fixture.seriesLessTheCopy.pace == Fixture.series.pace)
  }

  /// As the screens show it at launch on the store of a Scan of the series
  /// Fixture: the Photo Group of the first Photo and its copy is gone, as
  /// it is left with one Photo.
  @MainActor @Test(.waitLimit)
  func launchedOnTheSeriesStoreTheSeriesLessTheCopyFixtureLeavesThePhotoGroupOfTheShots()
    async throws
  {
    let store = try await storeScanned(Fixture.series.photos)
    let model = try model(of: Fixture.seriesLessTheCopy.photos, store: store)

    await model.open()
    await model.waitUntilTheLibraryCheckStops()

    #expect(model.photoGroups.map(\.id) == [seriesPhotoGroups[1]])
  }

  /// Its sixteen Photos, an hour apart, and the copy of each, by the number
  /// of the Photo, from 1.
  private let manyPhotoGroupsPhotos = (1...16).map { "many-photo-groups-\($0)" }
  private let manyPhotoGroupsCopies = (1...16).map { "many-photo-groups-copy-\($0)" }

  @Test func theManyPhotoGroupsFixtureHoldsSixteenPhotosASmallerCopyOfEachWeeksLaterAndANewPhoto()
    throws
  {
    let photos = Fixture.manyPhotoGroups.photos.map(\.photo)
    let (photosCopied, copies) = (photos[..<16], photos[16..<32])
    let new = try #require(photos.last)

    #expect(
      photos.map(\.id) == manyPhotoGroupsPhotos + manyPhotoGroupsCopies + [
        "many-photo-groups-new-photo"
      ])
    #expect(Fixture.manyPhotoGroups.photos.allSatisfy { !$0.isHidden })
    #expect(
      zip(photosCopied, photosCopied.dropFirst()).allSatisfy {
        $1.creationDate.timeIntervalSince($0.creationDate) == 3_600
      })
    #expect(
      zip(photosCopied, copies).enumerated().allSatisfy { index, pair in
        pair.1.creationDate.timeIntervalSince(pair.0.creationDate)
          == Double(index + 1) * 7 * 86_400 && pair.1.pixelSize.width < pair.0.pixelSize.width
      })
    #expect(photos.dropLast().allSatisfy { $0.creationDate < new.creationDate })
    #expect(photos.allSatisfy { !$0.isFavorite && !$0.isEdited && !$0.isScreenshot })
  }

  /// Sixteen Photo Groups, newest first by their copies, each of its copy
  /// and its Photo, each of another day, its copy's: the eight newest to
  /// review, and the eight oldest reviewed, keeping the Photo; the new Photo
  /// in none.
  @MainActor @Test
  func aScanOfTheManyPhotoGroupsFixtureFindsEightPhotoGroupsToReviewAndEightReviewed() async throws
  {
    let fixture = Fixture.manyPhotoGroups
    let model = LibraryModel(
      library: InMemoryPhotoLibrary(fixture.photos), analyzer: StandInAnalyzer(),
      store: try SwiftDataStore(holding: fixture.decisions))

    await model.scan()

    let newestFirst = Array((0..<16).reversed())
    #expect(
      model.photoGroups.map { $0.photos.map(\.id) }
        == newestFirst.map { [manyPhotoGroupsCopies[$0], manyPhotoGroupsPhotos[$0]] })
    #expect(model.photoGroupsToReview.map(\.id) == Array(model.photoGroups.map(\.id).prefix(8)))
    #expect(model.reviewedPhotoGroups.map(\.id) == Array(model.photoGroups.map(\.id).suffix(8)))
    #expect(
      model.reviewedPhotoGroups.map(\.keepers)
        == newestFirst.suffix(8).map { [manyPhotoGroupsPhotos[$0]] })
    let dates = model.photoGroups.map(\.date)
    #expect(zip(dates, dates.dropFirst()).allSatisfy { $0.timeIntervalSince($1) > 86_400 })
  }

  /// With when each Photo was last modified as the User reviewed it, keeping
  /// the Photo, its Suggestion's Keeper, and not its smaller copy.
  @MainActor @Test
  func theManyPhotoGroupsFixturesDecisionsAreThoseDoneMakesOnItsEightOldestPhotoGroups()
    async throws
  {
    let store = try SwiftDataStore()
    let model = LibraryModel(
      library: InMemoryPhotoLibrary(Fixture.manyPhotoGroups.photos), analyzer: StandInAnalyzer(),
      store: store)
    await model.scan()

    for photoGroup in model.photoGroups.suffix(8) {
      await model.confirm(photoGroup.id)
    }

    #expect(try await Set(store.decisions()) == Set(Fixture.manyPhotoGroups.decisions))
  }

  /// So that a Scan groups it into no Photo Group, at any similarity
  /// threshold.
  @Test func theNewPhotoOfTheManyPhotoGroupsFixtureLiesFartherThanTheLoosestThreshold() async throws
  {
    let prints = await featurePrintsByPhoto(of: Fixture.manyPhotoGroups)
    let new = try #require(prints["many-photo-groups-new-photo"])

    let closest = prints.filter { $0.key != "many-photo-groups-new-photo" }.values
      .map { new.distance(to: $0) }.min()

    #expect(prints.count == 33)
    #expect(try #require(closest) > DefaultThreshold.loosestSimilarity)
  }

  /// Half an hour past the week, so that no copy is taken within the time
  /// window of another Photo: a week after its Photo, it would be taken as
  /// the Photo 168 after that one, as they are an hour apart.
  @Test
  func theThousandCopiesFixtureHoldsAThousandPhotosAndASmallerCopyOfEachAWeekAndHalfAnHourLater() {
    let photos = Fixture.thousandCopies.photos.map(\.photo)
    let (photosCopied, copies) = (photos[..<1_000], photos[1_000...])

    #expect(photos.count == 2_000)
    #expect(Fixture.thousandCopies.photos.allSatisfy { !$0.isHidden })
    #expect(
      zip(photosCopied, copies).allSatisfy {
        $1.creationDate.timeIntervalSince($0.creationDate) == 7 * 86_400 + 1_800
          && $1.pixelSize.width < $0.pixelSize.width
      })
    #expect(
      copies.allSatisfy { copy in
        photosCopied.allSatisfy {
          abs(copy.creationDate.timeIntervalSince($0.creationDate)) > GroupingSettings.timeWindow
        }
      })
  }

  /// So that the screens write their number with its digits grouped.
  @MainActor @Test
  func aScanOfTheThousandCopiesFixtureFindsAThousandPhotoGroupsOfAPhotoAndItsCopy() async throws {
    let model = try model(of: Fixture.thousandCopies.photos)

    await model.scan()

    #expect(model.photoGroupsToReview.count == 1_000)
    #expect(model.photoGroups.allSatisfy { $0.photos.count == 2 })
  }

  /// Its five Photos, an hour apart, by their numbers, from 1, and how many
  /// copies of each it holds.
  private let photosOfManySizes = (1...5).map { "photo-groups-of-many-sizes-\($0)" }
  private let copiesOfEachOfManySizes = [1, 3, 2, 3, 1]

  /// The last copy of each Photo as many weeks after it as its number, and
  /// those before a day apart before that, so that each Photo Group is of
  /// another day, its last copy's.
  @Test
  func thePhotoGroupsOfManySizesFixtureHoldsFivePhotosAndOneToThreeSmallerCopiesOfEachWeeksLater()
    throws
  {
    let photos = Dictionary(
      uniqueKeysWithValues: Fixture.photoGroupsOfManySizes.photos.map { ($0.photo.id, $0.photo) })

    #expect(photos.count == 15)
    #expect(Fixture.photoGroupsOfManySizes.photos.allSatisfy { !$0.isHidden })
    for (index, photoID) in photosOfManySizes.enumerated() {
      let photo = try #require(photos[photoID])
      #expect(
        photo.creationDate.timeIntervalSince(GeneratedPhoto.firstDate) == Double(index) * 3_600)
      let copies = copiesOfEachOfManySizes[index]
      for copy in 1...copies {
        let copied = try #require(photos["photo-groups-of-many-sizes-copy-\(index + 1)-\(copy)"])
        let weeks = Double(index + 1) * 7 * 86_400
        #expect(
          copied.creationDate.timeIntervalSince(photo.creationDate)
            == weeks - Double(copies - copy) * 86_400)
        #expect(copied.pixelSize.width < photo.pixelSize.width)
      }
    }
    #expect(photos.values.allSatisfy { !$0.isFavorite && !$0.isEdited && !$0.isScreenshot })
  }

  /// Five Photo Groups, newest first by their last copies, each of another
  /// day, its last copy's, of two, four, three, four and two Photos, each
  /// keeping its Photo: so that they lie in an order of their sizes other
  /// than newest first, and two of each size but three.
  @MainActor @Test
  func aScanOfThePhotoGroupsOfManySizesFixtureFindsFivePhotoGroupsOfTwoFourThreeFourAndTwoPhotos()
    async throws
  {
    let model = try model(of: Fixture.photoGroupsOfManySizes.photos)

    await model.scan()

    #expect(model.photoGroups.map(\.id) == photoGroupsOfManySizes)
    #expect(model.photoGroups.map(\.photos.count) == [2, 4, 3, 4, 2])
    #expect(model.photoGroups.map(\.keepers) == photosOfManySizes.reversed().map { [$0] })
    let dates = model.photoGroups.map(\.date)
    #expect(zip(dates, dates.dropFirst()).allSatisfy { $0.timeIntervalSince($1) > 86_400 })
  }

  @Test func theFixtureOfManySizesChangingWhileAwayHoldsThatOfManySizesUntilTheAppLeaves() {
    let fixture = Fixture.photoGroupsOfManySizesChangingWhileAway

    #expect(fixture.photos.map(\.photo) == Fixture.photoGroupsOfManySizes.photos.map(\.photo))
    #expect(fixture.pace == Fixture.photoGroupsOfManySizes.pace)
  }

  @Test
  func onceTheAppLeftTheFixtureOfManySizesChangingWhileAwayHoldsItLessTheFirstCopyOfTheSecond() {
    #expect(
      Fixture.photoGroupsOfManySizesChangingWhileAway.photosWhileAway?.map(\.photo)
        == Fixture.photoGroupsOfManySizes.photos.map(\.photo).filter {
          $0.id != "photo-groups-of-many-sizes-copy-2-1"
        })
  }

  /// As the screens show it on a return to the foreground, after Done on the
  /// Photo Group of the second Photo: it holds three Photos, of the same day
  /// as before, its last copy's, and is to review again, changed since its
  /// Decision.
  @MainActor @Test(.waitLimit)
  func
    onItsReturnTheFixtureOfManySizesChangingWhileAwayLeavesThePhotoGroupOfTheSecondPhotoOfThreeChanged()
    async throws
  {
    let library = InMemoryPhotoLibrary(fixture: .photoGroupsOfManySizesChangingWhileAway)
    let model = LibraryModel(
      library: library, analyzer: StandInAnalyzer(), store: try SwiftDataStore())
    await model.open()
    await model.scan()
    try #require(model.photoGroups.map(\.id) == photoGroupsOfManySizes)
    let date = model.photoGroups[3].date
    await model.confirm(photoGroupsOfManySizes[3])

    model.leaveTheForeground()
    library.appLeftTheForeground()
    await model.open()

    let changed = photoGroupsOfManySizes[3].filter { $0 != "photo-groups-of-many-sizes-copy-2-1" }
    #expect(
      model.photoGroups.map(\.id) == photoGroupsOfManySizes.prefix(3) + [
        changed, photoGroupsOfManySizes[4],
      ])
    #expect(model.photoGroups[3].date == date)
    #expect(model.photoGroups[3].hasChangedSinceItsDecision)
    #expect(model.photoGroupsToReview.count == 5)
  }

  @Test func theEmptyFixtureHoldsNoPhoto() {
    #expect(Fixture.empty.photos.isEmpty)
  }

  @Test(arguments: [
    "small", "large", "thousands", "empty", "failing-and-icloud", "limited", "copies-far-apart",
    "copies-far-apart-with-another-copy", "copies-far-apart-with-a-favorite",
    "copies-far-apart-offline", "series", "series-with-a-chain", "screenshots",
    "favorites-and-edited", "reviewed", "reviewed-changing-before-deleting",
    "reviewed-all-changing-before-deleting", "reviewed-once-deleted", "reviewed-with-a-new-photo",
    "series-less-the-copy", "many-photo-groups", "thousand-copies", "photo-groups-of-many-sizes",
    "photo-groups-of-many-sizes-changing-while-away",
  ])
  func aFixtureIsFoundByItsName(name: String) {
    #expect(Fixture.named(name)?.name == name)
  }

  @Test func noFixtureHasAnUnknownName() {
    #expect(Fixture.named("unknown") == nil)
  }
#endif
