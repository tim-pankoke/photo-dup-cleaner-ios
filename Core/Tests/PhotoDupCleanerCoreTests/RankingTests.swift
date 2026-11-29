import Foundation
import PhotoDupCleanerCore
import Testing

// Ranking on values the tests choose (spec 0001, Ranking: the Suggestion),
// with the default settings unless a test says otherwise.

/// A Photo of a Cluster to rank, identified as given, with the library
/// status and the findings given: by default neither a favorite nor edited,
/// at the size of a Photo from an iPhone's camera, without a face, with an
/// aesthetics score of 0.5 and a sharpness of 0.25.
private func toRank(
  _ id: Photo.ID, isFavorite: Bool = false, isEdited: Bool = false,
  pixelSize: PixelSize = PixelSize(width: 4032, height: 3024), aestheticsScore: Float = 0.5,
  faceCaptureQuality: Float? = nil, sharpness: Float = 0.25
) -> AnalyzedPhoto {
  let taken = Date(timeIntervalSince1970: 1_780_308_000)
  return AnalyzedPhoto(
    Photo(
      id: id, creationDate: taken, modificationDate: taken, pixelSize: pixelSize,
      isFavorite: isFavorite, isEdited: isEdited),
    findings: analysis(
      of: id, aestheticsScore: aestheticsScore, faceCaptureQuality: faceCaptureQuality,
      sharpness: sharpness
    ).findings)
}

/// The Suggestion for a Cluster of the Photos given, in its order, with the
/// settings given.
private func suggestion(
  _ photos: AnalyzedPhoto..., settings: RankingSettings = RankingSettings()
) -> Suggestion {
  Ranking.suggestion(for: photos, settings: settings)
}

@Test func aFavoriteRanksFirstAndIsTheOnlyKeeperThoughTheOthersScoreHigher() {
  let suggestion = suggestion(
    toRank("sharp", sharpness: 1), toRank("favorite", isFavorite: true, sharpness: 0.25),
    toRank("sharper", sharpness: 2))

  #expect(suggestion.rankedPhotos.map(\.id) == ["favorite", "sharper", "sharp"])
  #expect(suggestion.keepers == ["favorite"])
}

@Test func everyFavoriteIsAKeeperAndTheScoreRanksTheFavoritesAmongThemselves() {
  let suggestion = suggestion(
    toRank("favorite", isFavorite: true, sharpness: 1), toRank("sharpest", sharpness: 4),
    toRank("sharper favorite", isFavorite: true, sharpness: 2))

  #expect(suggestion.rankedPhotos.map(\.id) == ["sharper favorite", "favorite", "sharpest"])
  #expect(suggestion.keepers == ["favorite", "sharper favorite"])
  #expect(suggestion.rankedPhotos.map(\.isKeeper) == [true, true, false])
}

@Test func byDefaultEditedPhotosRankAfterTheFavoritesAndAheadOfTheRestThoughTheyScoreLower() {
  let suggestion = suggestion(
    toRank("sharpest", sharpness: 8), toRank("edited", isEdited: true, sharpness: 1),
    toRank("favorite", isFavorite: true, sharpness: 2),
    toRank("sharper edited", isEdited: true, sharpness: 4))

  #expect(
    suggestion.rankedPhotos.map(\.id) == ["favorite", "sharper edited", "edited", "sharpest"])
  #expect(suggestion.keepers == ["favorite"])
}

@Test func byDefaultAnEditedPhotoIsTheKeeperOfAClusterWithoutAFavorite() {
  let suggestion = suggestion(
    toRank("sharpest", sharpness: 8), toRank("edited", isEdited: true, sharpness: 1))

  #expect(suggestion.rankedPhotos.map(\.id) == ["edited", "sharpest"])
  #expect(suggestion.keepers == ["edited"])
}

@Test func anEditedFavoriteRanksAmongTheFavoritesByItsScore() {
  let suggestion = suggestion(
    toRank("edited favorite", isFavorite: true, isEdited: true, sharpness: 1),
    toRank("favorite", isFavorite: true, sharpness: 2))

  #expect(suggestion.rankedPhotos.map(\.id) == ["favorite", "edited favorite"])
}

@Test func withoutPreferringEditedPhotosTheScoreRanksThemAmongTheRest() {
  var settings = RankingSettings()
  settings.prefersEditedPhotos = false

  let suggestion = suggestion(
    toRank("sharpest", sharpness: 8), toRank("edited", isEdited: true, sharpness: 1),
    toRank("favorite", isFavorite: true, sharpness: 2),
    toRank("sharper edited", isEdited: true, sharpness: 4), settings: settings)

  #expect(
    suggestion.rankedPhotos.map(\.id) == ["favorite", "sharpest", "sharper edited", "edited"])
  #expect(suggestion.keepers == ["favorite"])
}

@Test func withoutPreferringEditedPhotosTheBestScoreIsTheKeeperOfAClusterWithoutAFavorite() {
  var settings = RankingSettings()
  settings.prefersEditedPhotos = false

  let suggestion = suggestion(
    toRank("edited", isEdited: true, sharpness: 1), toRank("sharpest", sharpness: 8),
    settings: settings)

  #expect(suggestion.keepers == ["sharpest"])
}

@Test func byDefaultTheSettingsPreferEditedPhotos() {
  #expect(RankingSettings().prefersEditedPhotos)
}

@Test(arguments: [0, 1, 2, 3])
func theKeepersRankAheadOfEveryOtherPhoto(favorites: Int) {
  let photos = (0..<4).map { index in
    toRank(
      "photo-\(index)", isFavorite: index >= 4 - favorites, isEdited: index == 0,
      sharpness: Float(1 + index))
  }

  let suggestion = Ranking.suggestion(for: photos, settings: RankingSettings())

  let keepers = max(favorites, 1)
  #expect(suggestion.keepers.count == keepers)
  #expect(Set(suggestion.rankedPhotos.prefix(keepers).map(\.id)) == suggestion.keepers)
  #expect(suggestion.rankedPhotos.map(\.isKeeper) == (0..<4).map { $0 < keepers })
}

@Test func withoutAFavoriteTheFirstRankedPhotoIsTheOnlyKeeper() {
  let suggestion = suggestion(toRank("sharp", sharpness: 1), toRank("sharper", sharpness: 2))

  #expect(suggestion.rankedPhotos.map(\.id) == ["sharper", "sharp"])
  #expect(suggestion.keepers == ["sharper"])
  #expect(suggestion.rankedPhotos.map(\.isKeeper) == [true, false])
}

@Test func eachRankedPhotoHoldsItsRankFrom1ForTheFirst() {
  let suggestion = suggestion(
    toRank("sharp", sharpness: 1), toRank("sharpest", sharpness: 4),
    toRank("sharper", sharpness: 2))

  #expect(suggestion.rankedPhotos.map(\.id) == ["sharpest", "sharper", "sharp"])
  #expect(suggestion.rankedPhotos.map(\.rank) == [1, 2, 3])
}

/// The components of the Photos of the Suggestion, by their identifiers.
private func components(of suggestion: Suggestion) -> [Photo.ID: [Suggestion.Component: Score]] {
  Dictionary(uniqueKeysWithValues: suggestion.rankedPhotos.map { ($0.id, $0.components) })
}

@Test func sharpnessIsDividedByTheClustersHighest() {
  let suggestion = suggestion(
    toRank("sharp", sharpness: 1), toRank("sharper", sharpness: 2),
    toRank("sharpest", sharpness: 4))

  #expect(
    components(of: suggestion) == [
      "sharp": [.sharpness: 0.25], "sharper": [.sharpness: 0.5], "sharpest": [.sharpness: 1],
    ])
}

@Test func theAestheticsScoreIsMappedFromMinus1Through1To0Through1() {
  let suggestion = suggestion(
    toRank("worst", aestheticsScore: -1), toRank("poor", aestheticsScore: -0.5),
    toRank("middling", aestheticsScore: 0), toRank("best", aestheticsScore: 1))

  #expect(
    components(of: suggestion) == [
      "worst": [.aesthetics: 0], "poor": [.aesthetics: 0.25], "middling": [.aesthetics: 0.5],
      "best": [.aesthetics: 1],
    ])
}

@Test func thePixelCountIsDividedByTheClustersHighest() {
  let suggestion = suggestion(
    toRank("camera"), toRank("halved", pixelSize: PixelSize(width: 2016, height: 1512)),
    toRank("turned", pixelSize: PixelSize(width: 3024, height: 4032)))

  #expect(
    components(of: suggestion) == [
      "camera": [.pixelCount: 1], "halved": [.pixelCount: 0.25], "turned": [.pixelCount: 1],
    ])
}

@Test func faceQualityCountsAsVisionGivesItWhereEveryPhotoHasAFace() {
  let suggestion = suggestion(
    toRank("blinking", faceCaptureQuality: 0.25), toRank("smiling", faceCaptureQuality: 0.75))

  #expect(
    components(of: suggestion) == [
      "blinking": [.faceQuality: 0.25], "smiling": [.faceQuality: 0.75],
    ])
  #expect(suggestion.rankedPhotos.map(\.id) == ["smiling", "blinking"])
}

@Test func faceQualityDoesNotCountWhereOnePhotoHasNoFace() {
  let suggestion = suggestion(
    toRank("blinking", faceCaptureQuality: 0.25, sharpness: 2),
    toRank("smiling", faceCaptureQuality: 0.75, sharpness: 1), toRank("no face", sharpness: 1))

  #expect(
    components(of: suggestion) == [
      "blinking": [.sharpness: 1], "smiling": [.sharpness: 0.5], "no face": [.sharpness: 0.5],
    ])
  #expect(suggestion.rankedPhotos.first?.id == "blinking")
}

@Test func aFaceOfCaptureQuality0IsAFace() {
  let suggestion = suggestion(
    toRank("eyes shut", faceCaptureQuality: 0), toRank("smiling", faceCaptureQuality: 0.75))

  #expect(
    components(of: suggestion) == ["eyes shut": [.faceQuality: 0], "smiling": [.faceQuality: 0.75]])
}

@Test func aComponentOnWhichEveryPhotoIsEqualAddsNothing() {
  let suggestion = suggestion(
    toRank("sharp", aestheticsScore: 0.5, faceCaptureQuality: 0.5, sharpness: 1),
    toRank("sharper", aestheticsScore: 0.5, faceCaptureQuality: 0.5, sharpness: 2))

  #expect(
    components(of: suggestion) == ["sharp": [.sharpness: 0.5], "sharper": [.sharpness: 1]])
  #expect(suggestion.rankedPhotos.map(\.score) == [1, 0.5])
}

@Test func theDefaultWeightsAreThoseOfTheSpec() {
  #expect(
    RankingSettings().weights
      == RankingSettings.Weights(
        faceQuality: 0.35, sharpness: 0.25, aesthetics: 0.25, pixelCount: 0.15))
}

/// Two Photos to rank, each different from the other on every component:
/// "worse", whose components are face quality 0.5, sharpness 0.5,
/// aesthetics 0.5 and pixel count 0.25, or without its face 0.5, 0.5 and
/// 0.25; and "better", whose components are each 1, or without a face of
/// its own, which "worse" then has, 1, 1 and 1.
private func worseAndBetter(withFaces faces: Bool = true) -> [AnalyzedPhoto] {
  [
    toRank(
      "worse", pixelSize: PixelSize(width: 2016, height: 1512), aestheticsScore: 0,
      faceCaptureQuality: 0.5, sharpness: 1),
    toRank("better", aestheticsScore: 1, faceCaptureQuality: faces ? 1 : nil, sharpness: 2),
  ]
}

/// The score of the Photo identified, of those of the Suggestion.
private func score(of id: Photo.ID, in suggestion: Suggestion) throws -> Score {
  try #require(suggestion.rankedPhotos.first { $0.id == id }).score
}

/// Whether the score lies within rounding of the value expected: within
/// 1e-12 of it, since a sum of weighted components rounds in its last
/// digits.
private func isClose(_ score: Score, to expected: Double) -> Bool {
  abs(score.value - expected) < 1e-12
}

@Test func theScoreIsTheWeightedSumOfTheComponentsDividedByTheSumOfTheirWeights() throws {
  let suggestion = Ranking.suggestion(for: worseAndBetter(), settings: RankingSettings())

  // 0.35 · 0.5 + 0.25 · 0.5 + 0.25 · 0.5 + 0.15 · 0.25, of a sum of weights
  // of 1.
  #expect(isClose(try score(of: "worse", in: suggestion), to: 0.4625))
  #expect(isClose(try score(of: "better", in: suggestion), to: 1))
}

@Test func whereOnePhotoHasNoFaceTheWeightOfFaceQualityIsSpreadOverTheOthersInProportion()
  throws
{
  let suggestion = Ranking.suggestion(
    for: worseAndBetter(withFaces: false), settings: RankingSettings())

  // (0.25 · 0.5 + 0.25 · 0.5 + 0.15 · 0.25) / 0.65: of the weight of 0.35,
  // sharpness and aesthetics take 0.25 / 0.65 each, and pixel count
  // 0.15 / 0.65.
  #expect(isClose(try score(of: "worse", in: suggestion), to: 0.442_307_692_307_692_3))
  #expect(isClose(try score(of: "better", in: suggestion), to: 1))
}

@Test func weightsThatDoNotSumTo1GiveTheScoresOfTheirShares() throws {
  let doubled = RankingSettings(
    weights: RankingSettings.Weights(
      faceQuality: 0.7, sharpness: 0.5, aesthetics: 0.5, pixelCount: 0.3))
  let even = RankingSettings(
    weights: RankingSettings.Weights(faceQuality: 1, sharpness: 1, aesthetics: 1, pixelCount: 1))

  let underDoubled = Ranking.suggestion(for: worseAndBetter(), settings: doubled)
  let underEven = Ranking.suggestion(for: worseAndBetter(), settings: even)

  // The default weights doubled, and the mean of the components.
  #expect(isClose(try score(of: "worse", in: underDoubled), to: 0.4625))
  #expect(isClose(try score(of: "worse", in: underEven), to: 0.4375))
  #expect(isClose(try score(of: "better", in: underEven), to: 1))
}

@Test func aComponentOfWeight0CountsForNothing() throws {
  var settings = RankingSettings()
  settings.weights.sharpness = 0

  let suggestion = suggestion(
    toRank("sharper", aestheticsScore: 0, sharpness: 2),
    toRank("prettier", aestheticsScore: 0.5, sharpness: 1), settings: settings)

  #expect(suggestion.rankedPhotos.map(\.id) == ["prettier", "sharper"])
  // Aesthetics alone: 0.25 · 0.5 / 0.25 and 0.25 · 0.75 / 0.25.
  #expect(try score(of: "sharper", in: suggestion) == 0.5)
  #expect(try score(of: "prettier", in: suggestion) == 0.75)
  #expect(suggestion.rankedPhotos.allSatisfy { $0.components.keys.contains(.sharpness) })
}

@Test func whereEveryWeightOfTheComponentsThatCountIs0EveryPhotoScores0AndRanksInTheClustersOrder()
{
  var settings = RankingSettings()
  settings.weights.sharpness = 0

  let suggestion = suggestion(
    toRank("sharp", sharpness: 1), toRank("sharper", sharpness: 2), settings: settings)

  #expect(suggestion.rankedPhotos.map(\.id) == ["sharp", "sharper"])
  #expect(suggestion.rankedPhotos.map(\.score) == [0, 0])
  #expect(suggestion.keepers == ["sharp"])
}

@Test func theConfidenceOfAClusterOfTwoIsTheFirstScoreMinusTheSecond() {
  let suggestion = suggestion(toRank("sharp", sharpness: 1), toRank("sharper", sharpness: 4))

  #expect(suggestion.rankedPhotos.map(\.score) == [1, 0.25])
  #expect(suggestion.confidence == 0.75)
}

@Test func theConfidenceOfAClusterOfSeveralIsTheFirstScoreMinusTheSecondNotTheLast() {
  let suggestion = suggestion(
    toRank("sharp", sharpness: 1), toRank("sharpest", sharpness: 4),
    toRank("sharper", sharpness: 3))

  #expect(suggestion.rankedPhotos.map(\.score) == [1, 0.75, 0.25])
  #expect(suggestion.confidence == 0.25)
}

@Test func theConfidenceIsBelow0WhereAFavoriteRanksFirstThatScoresLowerThanTheSecond() {
  let suggestion = suggestion(
    toRank("sharpest", sharpness: 4), toRank("favorite", isFavorite: true, sharpness: 1))

  #expect(suggestion.rankedPhotos.map(\.id) == ["favorite", "sharpest"])
  #expect(suggestion.confidence == -0.75)
}

@Test func photosThatScoreTheSameHaveAConfidenceOf0() {
  #expect(suggestion(toRank("photo"), toRank("copy")).confidence == 0)
}

@Test func noPhotosHaveNoRankedPhotosNoKeeperAndAConfidenceOf0() {
  let suggestion = Ranking.suggestion(for: [], settings: RankingSettings())

  #expect(suggestion.rankedPhotos.isEmpty)
  #expect(suggestion.keepers.isEmpty)
  #expect(suggestion.confidence == 0)
}

@Test func aSinglePhotoIsItsKeeperWithAConfidenceOf0() {
  let suggestion = suggestion(toRank("photo"))

  #expect(suggestion.keepers == ["photo"])
  #expect(suggestion.confidence == 0)
}

@Test func photosEqualOnEveryComponentScore0AndRankInTheClustersOrder() {
  let suggestion = suggestion(toRank("photo"), toRank("copy"), toRank("another copy"))

  #expect(suggestion.rankedPhotos.map(\.id) == ["photo", "copy", "another copy"])
  #expect(suggestion.rankedPhotos.allSatisfy { $0.components.isEmpty && $0.score == 0 })
  #expect(suggestion.keepers == ["photo"])
}
