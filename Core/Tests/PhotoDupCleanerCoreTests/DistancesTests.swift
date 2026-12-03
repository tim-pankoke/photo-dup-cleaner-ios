import Foundation
import PhotoDupCleanerCore
import Testing

// The Distances the app keeps after a Scan (spec 0002, Grouping): those of
// every pair of the Analyses' Photos at most the loosest similarity
// threshold of 0.30 apart, whenever they were taken, computed from the
// feature prints' numbers in blocks, as matrix products.

/// Analyses of the feature prints given, of the Photos "photo-1" and so on.
private func analyses(of featurePrints: [[Float]]) -> [Analysis] {
  featurePrints.enumerated().map { analysis(of: "photo-\($0 + 1)", featurePrint: $1) }
}

/// The loosest similarity threshold, which every pair the app keeps lies
/// within.
private let loosestSimilarityThreshold = GroupingSettings.similarityThresholds.upperBound

@Test func theAppKeepsThePairsAtMostTheLoosestSimilarityThresholdApartAndGroupsThem() async {
  // From the first, the second lies 0.140625 + 0.140625 = 0.28125 away, and
  // the third 0.28125 + 0.25² = 0.34375; the second and the third 0.25² apart.
  let analyses = analyses(of: [[0, 0, 0], [0.375, 0.375, 0], [0.375, 0.375, 0.25]])
  // A day apart, beyond the time window of each other.
  let photos = analyses.enumerated().map { photo($1.photoID, takenDaysLater: Double($0)) }

  let distances = await Grouping.keptDistances(of: analyses)

  #expect(
    Set(distances.pairs) == [
      PhotoPair("photo-1", "photo-2", distance: 0.28125),
      PhotoPair("photo-2", "photo-3", distance: 0.0625),
    ])
  let photoGroups = Grouping.photoGroups(
    of: photos, findings: findings(of: analyses), distances: distances, settings: Settings())
  #expect(photoGroups.map(\.id) == [["photo-3", "photo-2"]])
}

/// The Distances the app keeps of two Analyses, of "photo-1" and "photo-2",
/// whose feature prints lie the given Distance apart, as the pairs of Photos
/// they join.
private func keptPairsOfTwoAnalyses(apart distance: Float) async -> [Set<Photo.ID>] {
  await Grouping.keptDistances(of: analyses(of: [[0], [distance.squareRoot()]])).pairs.map {
    [$0.first, $0.second]
  }
}

@Test func theAppKeepsTheDistanceOfTwoPhotosJustUnderTheLoosestSimilarityThresholdOf0Point30Apart()
  async
{
  #expect(await keptPairsOfTwoAnalyses(apart: 0.2996) == [["photo-1", "photo-2"]])
}

@Test func theAppKeepsNoDistanceOfTwoPhotosJustOverTheLoosestSimilarityThresholdOf0Point30Apart()
  async
{
  #expect(await keptPairsOfTwoAnalyses(apart: 0.3004).isEmpty)
}

@Test func noAnalysesHaveNoPair() {
  #expect(PhotoPair.pairs(of: [], atMost: loosestSimilarityThreshold).isEmpty)
}

@Test func oneAnalysisHasNoPair() {
  #expect(
    PhotoPair.pairs(of: analyses(of: [[0.6, 0.8]]), atMost: loosestSimilarityThreshold).isEmpty)
}

#if DEBUG
  @Test func anAnalysisAndItsCopyLieAtDistanceZeroOrAHairAbove() throws {
    let print = randomFeaturePrints(1, numbers: 768, in: 0..<0.07)[0]

    let pairs = PhotoPair.pairs(
      of: analyses(of: [print, print]), atMost: loosestSimilarityThreshold)

    let distance = try #require(pairs.first?.distance)
    #expect(pairs.count == 1)
    #expect(distance >= 0)
    #expect(distance < 1e-5)
  }

  /// Two Photos, in any order.
  private struct Unordered: Hashable {
    let photoIDs: Set<Photo.ID>
  }

  @Test func theDistancesKeptAcrossBlocksAreThoseOfTheirFeaturePrintsAndAreAllThatLieWithin() {
    // Over two blocks and a few Photos more, and each number from 0 up to
    // 0.6, so that about half the pairs lie within 0.5.
    let limit: Distance = 0.5
    let analyses = analyses(
      of: randomFeaturePrints(2 * PhotoPair.photosPerBlock + 3, numbers: 8, in: 0..<0.6))

    let pairs = PhotoPair.pairs(of: analyses, atMost: limit)

    let kept = Dictionary(
      pairs.map { (Unordered(photoIDs: [$0.first, $0.second]), $0.distance) },
      uniquingKeysWith: { first, _ in first })
    #expect(kept.count == pairs.count, "a pair comes twice")
    #expect(pairs.allSatisfy { $0.first != $0.second }, "a Photo pairs with itself")
    // A pair whose Distance lies within a hair of the limit may fall on
    // either side of it, since the app's Distances round otherwise.
    var mismatches: [String] = []
    var within = 0
    for (index, analysis) in analyses.enumerated() {
      for other in analyses.dropFirst(index + 1) {
        let distance = analysis.findings.featurePrint.distance(to: other.findings.featurePrint)
        let pair = Unordered(photoIDs: [analysis.photoID, other.photoID])
        if let keptDistance = kept[pair] {
          if abs(keptDistance.value - distance.value) > 1e-5
            || distance.value > limit.value + 1e-5
          {
            mismatches.append("\(pair.photoIDs): \(keptDistance) kept, \(distance) between them")
          }
        } else if distance.value <= limit.value - 1e-5 {
          mismatches.append("\(pair.photoIDs): \(distance) between them, not kept")
        }
        if distance <= limit { within += 1 }
      }
    }
    #expect(mismatches.isEmpty, "\(mismatches.prefix(5))")
    #expect(within > 100_000)
  }
#endif
