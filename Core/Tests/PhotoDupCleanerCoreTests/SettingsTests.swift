import Foundation
import PhotoDupCleanerCore
import Testing

// The settings (spec 0002, Settings): their defaults, and the ranges the
// sliders of the Settings screen move them in.

@Test func byDefaultTheSettingsAreThoseOfSpec0002() {
  let settings = Settings()

  #expect(settings.grouping.similarityThreshold == 0.18)
  #expect(!settings.grouping.groupsScreenshots)
  #expect(
    settings.ranking.weights
      == RankingSettings.Weights(
        faceQuality: 0.35, sharpness: 0.25, aesthetics: 0.25, pixelCount: 0.15))
  #expect(settings.ranking.prefersEditedPhotos)
}

@Test(
  arguments: [(0.30, 0.30), (0.3001, 0.30), (0.10, 0.10), (0.0999, 0.10)] as [(Distance, Distance)]
)
func theSimilarityThresholdStaysFrom0Point10To0Point30(set: Distance, kept: Distance) {
  var settings = GroupingSettings()

  settings.similarityThreshold = set

  #expect(settings.similarityThreshold == kept)
}

@Test(
  arguments: Suggestion.Component.allCases,
  [(1, 1), (1.0001, 1), (0, 0), (-0.0001, 0)] as [(Double, Double)])
func eachWeightStaysFrom0To1(component: Suggestion.Component, values: (set: Double, kept: Double)) {
  var weights = RankingSettings.Weights()

  weights[component] = values.set

  #expect(weights[component] == values.kept)
}

@Test(
  arguments: [
    (.faceQuality, RankingSettings.Weights(faceQuality: 0.9)),
    (.sharpness, RankingSettings.Weights(sharpness: 0.9)),
    (.aesthetics, RankingSettings.Weights(aesthetics: 0.9)),
    (.pixelCount, RankingSettings.Weights(pixelCount: 0.9)),
  ] as [(Suggestion.Component, RankingSettings.Weights)])
func settingAWeightChangesThatWeightAlone(
  component: Suggestion.Component, expected: RankingSettings.Weights
) {
  var weights = RankingSettings.Weights()

  weights[component] = 0.9

  #expect(weights == expected)
  #expect(weights[component] == 0.9)
}

@Test(arguments: [(0.5, 0.30), (0.05, 0.10)] as [(Distance, Distance)])
func settingsMadeWithValuesBeyondTheirRangesKeepThemInTheirRanges(
  given: Distance, kept: Distance
) {
  let grouping = GroupingSettings(similarityThreshold: given)
  let weights = RankingSettings.Weights(
    faceQuality: -1, sharpness: 2, aesthetics: 0.5, pixelCount: 1.5)

  #expect(grouping.similarityThreshold == kept)
  #expect(
    weights
      == RankingSettings.Weights(faceQuality: 0, sharpness: 1, aesthetics: 0.5, pixelCount: 1))
}
