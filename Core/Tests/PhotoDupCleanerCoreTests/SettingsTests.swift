import Foundation
import PhotoDupCleanerCore
import Testing

// The settings (spec 0001, Settings): their defaults, the ranges the
// Calibration panel's sliders move them in, and the Duplicate threshold
// never above the Similar threshold.

@Test func byDefaultTheSettingsAreThoseOfSpec0001() {
  let settings = Settings()

  #expect(settings.grouping.duplicateThreshold == 0.10)
  #expect(settings.grouping.similarThreshold == 0.50)
  #expect(settings.grouping.timeWindow == 120)
  #expect(!settings.grouping.groupsScreenshots)
  #expect(
    settings.ranking.weights
      == RankingSettings.Weights(
        faceQuality: 0.35, sharpness: 0.25, aesthetics: 0.25, pixelCount: 0.15))
  #expect(settings.ranking.prefersEditedPhotos)
}

@Test(arguments: [(0.5, 0.5), (0.5001, 0.5), (0, 0), (-0.0001, 0)] as [(Distance, Distance)])
func theDuplicateThresholdStaysFrom0To0Point5(set: Distance, kept: Distance) {
  var settings = GroupingSettings(similarThreshold: 1)

  settings.duplicateThreshold = set

  #expect(settings.duplicateThreshold == kept)
}

@Test(arguments: [(1, 1), (1.0001, 1), (0, 0), (-0.0001, 0)] as [(Distance, Distance)])
func theSimilarThresholdStaysFrom0To1(set: Distance, kept: Distance) {
  var settings = GroupingSettings(duplicateThreshold: 0)

  settings.similarThreshold = set

  #expect(settings.similarThreshold == kept)
}

@Test(arguments: [(600, 600), (600.5, 600), (10, 10), (9.5, 10)] as [(TimeInterval, TimeInterval)])
func theTimeWindowStaysFrom10SecondsTo10Minutes(set: TimeInterval, kept: TimeInterval) {
  var settings = GroupingSettings()

  settings.timeWindow = set

  #expect(settings.timeWindow == kept)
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

@Test func theDuplicateThresholdRaisedToTheSimilarThresholdLeavesIt() {
  var settings = GroupingSettings(duplicateThreshold: 0.1, similarThreshold: 0.4)

  settings.duplicateThreshold = 0.4

  #expect(settings.duplicateThreshold == 0.4)
  #expect(settings.similarThreshold == 0.4)
}

@Test func theDuplicateThresholdRaisedAboveTheSimilarThresholdRaisesItToo() {
  var settings = GroupingSettings(duplicateThreshold: 0.1, similarThreshold: 0.4)

  settings.duplicateThreshold = 0.45

  #expect(settings.duplicateThreshold == 0.45)
  #expect(settings.similarThreshold == 0.45)
}

@Test func theSimilarThresholdLoweredToTheDuplicateThresholdLeavesIt() {
  var settings = GroupingSettings(duplicateThreshold: 0.1, similarThreshold: 0.4)

  settings.similarThreshold = 0.1

  #expect(settings.duplicateThreshold == 0.1)
  #expect(settings.similarThreshold == 0.1)
}

@Test func theSimilarThresholdLoweredBelowTheDuplicateThresholdLowersItToo() {
  var settings = GroupingSettings(duplicateThreshold: 0.1, similarThreshold: 0.4)

  settings.similarThreshold = 0.05

  #expect(settings.duplicateThreshold == 0.05)
  #expect(settings.similarThreshold == 0.05)
}

@Test func theDuplicateThresholdRaisedBeyondItsRangeRaisesTheSimilarThresholdOnlyToItsTop() {
  var settings = GroupingSettings(duplicateThreshold: 0.1, similarThreshold: 0.4)

  settings.duplicateThreshold = 0.7

  #expect(settings.duplicateThreshold == 0.5)
  #expect(settings.similarThreshold == 0.5)
}

@Test func settingsMadeWithTheDuplicateThresholdAboveTheSimilarThresholdRaiseTheSimilarThreshold() {
  let settings = GroupingSettings(duplicateThreshold: 0.4, similarThreshold: 0.3)

  #expect(settings.duplicateThreshold == 0.4)
  #expect(settings.similarThreshold == 0.4)
}

@Test func settingsMadeWithValuesBeyondTheirRangesKeepThemInTheirRanges() {
  let grouping = GroupingSettings(duplicateThreshold: -1, similarThreshold: 2, timeWindow: 3_600)
  let weights = RankingSettings.Weights(
    faceQuality: -1, sharpness: 2, aesthetics: 0.5, pixelCount: 1.5)

  #expect(grouping.duplicateThreshold == 0)
  #expect(grouping.similarThreshold == 1)
  #expect(grouping.timeWindow == 600)
  #expect(
    weights
      == RankingSettings.Weights(faceQuality: 0, sharpness: 1, aesthetics: 0.5, pixelCount: 1))
}
