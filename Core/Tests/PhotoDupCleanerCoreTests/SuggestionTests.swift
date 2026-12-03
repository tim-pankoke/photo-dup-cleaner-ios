// The Library Model under test runs on the Stand-ins, which exist in debug
// builds only.
#if DEBUG
  import PhotoDupCleanerCore
  import Testing

  // The Suggestions of the Photo Groups the Library Model groups (spec 0001,
  // Ranking: the Suggestion), on the favorites-and-edited Fixture: its
  // series of three shots, the third edited, and newest first after it its
  // second Photo, with a copy edited and a copy marked a favorite, and its
  // first Photo, with two copies marked favorites.

  /// The second Photo of the favorites-and-edited Fixture and its copies, in
  /// rank order: the favorite, the edited copy, and the second Photo itself.
  private let copiesInRankOrder = [
    "favorites-and-edited-favorite", "favorites-and-edited-edited", "favorites-and-edited-2",
  ]

  /// The first Photo of the favorites-and-edited Fixture and its copies, in
  /// rank order: the favorite copy at the first Photo's size, the smaller
  /// favorite copy, and the first Photo itself.
  private let copiesOfTheFirstInRankOrder = [
    "favorites-and-edited-favorite-copy", "favorites-and-edited-smaller-favorite-copy",
    "favorites-and-edited-1",
  ]

  @MainActor @Test func aScanSuggestsTheFavoriteAsTheKeeperOfItsPhotoGroupAheadOfTheEditedCopy()
    async throws
  {
    let model = try model(of: Fixture.favoritesAndEdited.photos)

    await model.scan()

    let copies = try #require(model.photoGroups.sharingTheMostPhotos(with: copiesInRankOrder))
    #expect(Set(copies.id) == Set(copiesInRankOrder))
    #expect(copies.suggestion.rankedPhotos.map(\.id) == copiesInRankOrder)
    #expect(copies.suggestion.keepers == ["favorites-and-edited-favorite"])
  }

  @MainActor @Test
  func aScanSuggestsTheEditedShotAsTheKeeperOfASeriesWithoutAFavoriteThoughItScoresLowest()
    async throws
  {
    let model = try model(of: Fixture.favoritesAndEdited.photos)

    await model.scan()

    // The oldest Photo Group.
    let series = try #require(model.photoGroups.last)
    #expect(Set(series.id) == Set((1...3).map { "favorites-and-edited-shot-\($0)" }))
    let ranked = series.suggestion.rankedPhotos
    #expect(ranked.first?.id == "favorites-and-edited-shot-3")
    #expect(series.suggestion.keepers == ["favorites-and-edited-shot-3"])
    #expect(ranked.dropFirst().allSatisfy { $0.score > ranked[0].score })
  }

  /// The shots differ in what they show, and so in their sharpness and
  /// aesthetics, and not in their pixel count; and the Stand-in analyzer
  /// finds no face. So where one component alone has a weight, their scores
  /// differ on either of the first two, and are 0 on any other.
  @MainActor @Test(arguments: Suggestion.Component.allCases)
  func theShotsOfASeriesScoreOnTheComponentsTheyDifferOn(component: Suggestion.Component)
    async throws
  {
    let model = try model(of: Fixture.favoritesAndEdited.photos)
    var weights = RankingSettings.Weights(
      faceQuality: 0, sharpness: 0, aesthetics: 0, pixelCount: 0)
    weights[component] = 1
    model.settings.ranking.weights = weights

    await model.scan()

    // The oldest Photo Group.
    let scores = try #require(model.photoGroups.last).suggestion.rankedPhotos.map(\.score)
    #expect(scores.count == 3)
    switch component {
    case .sharpness, .aesthetics: #expect(Set(scores).count == 3)
    case .faceQuality, .pixelCount: #expect(scores == [0, 0, 0])
    }
  }

  @MainActor @Test func theCopiesOfAPhotoScoreOnTheirPixelCountAloneAndTheFavoriteLowest()
    async throws
  {
    let model = try model(of: Fixture.favoritesAndEdited.photos)

    await model.scan()

    // Copies of one image show the same, and only the favorite, saved again
    // at 1600 × 1200, has fewer pixels than the 4032 × 3024 of the others.
    let copies = try #require(model.photoGroups.sharingTheMostPhotos(with: copiesInRankOrder))
    let ranked = copies.suggestion.rankedPhotos
    #expect(Set(copies.id) == Set(copiesInRankOrder))
    #expect(isClose(ranked[0].score, to: 1_920_000 / 12_192_768))
    #expect(ranked.dropFirst().map(\.score) == [1, 1])
  }

  @MainActor @Test
  func aScanKeepsEveryFavoriteOfAPhotoGroupThoughOneScoresLowerThanAPhotoItDoesNotKeep()
    async throws
  {
    let model = try model(of: Fixture.favoritesAndEdited.photos)

    await model.scan()

    // The second of three Photo Groups, newest first. Copies of one image
    // show the same, so only their pixel counts differ: the smaller
    // favorite's 2016 × 1512 is a quarter of the 4032 × 3024 of the others.
    try #require(model.photoGroups.count == 3)
    let copies = model.photoGroups[1]
    #expect(Set(copies.id) == Set(copiesOfTheFirstInRankOrder))
    let ranked = copies.suggestion.rankedPhotos
    #expect(ranked.map(\.id) == copiesOfTheFirstInRankOrder)
    #expect(copies.suggestion.keepers == Set(copiesOfTheFirstInRankOrder.prefix(2)))
    #expect(ranked.map(\.score) == [1, 0.25, 1])
  }

  @MainActor @Test
  func aFavoriteSetAfterAScanIsAKeeperAtTheNextScanWithoutANewAnalysis() async throws {
    let photos = Fixture.favoritesAndEdited.photos
    let (model, library, analyzer, _) = try await scanned(photos)
    let firstShot = "favorites-and-edited-shot-1"
    #expect(
      try #require(model.photoGroups.last).suggestion.keepers == ["favorites-and-edited-shot-3"])
    let analyzed = analyzer.calls

    // Marked a favorite in Photos, which leaves its modification date, and
    // so its Analysis, as they are.
    library.change(to: photos.map { $0.photo.id == firstShot ? $0.changed(isFavorite: true) : $0 })
    await model.scan()

    #expect(analyzer.calls == analyzed)
    let series = try #require(model.photoGroups.last)
    #expect(series.suggestion.keepers == [firstShot])
    #expect(series.suggestion.rankedPhotos.first?.id == firstShot)
  }
#endif
