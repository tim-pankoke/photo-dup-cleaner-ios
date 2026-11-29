import PhotoDupCleanerCore
import Testing

// The distances the app keeps after a Scan (spec 0001, Distances): those of
// every pair of the Analyses' Photos at most a limit apart, computed from the
// feature prints' numbers in blocks, as matrix products.

/// Analyses of the feature prints given, of the Photos "photo-1" and so on.
private func analyses(of featurePrints: [[Float]]) -> [Analysis] {
  featurePrints.enumerated().map { analysis(of: "photo-\($0 + 1)", featurePrint: $1) }
}

/// The highest Duplicate threshold, which every pair the app keeps lies
/// within.
private let highestDuplicateThreshold = GroupingSettings.duplicateThresholds.upperBound

@Test func theAppKeepsThePairsAtMostTheHighestDuplicateThresholdOfHalfApartAndGroupsThem() async {
  // From the first, the second lies 0.25 + 0.25 = 0.5 away, and the third
  // 0.5 + 0.0625² = 0.50390625; the second and the third 0.0625² apart.
  let analyses = analyses(of: [[0, 0, 0], [0.5, 0.5, 0], [0.5, 0.5, 0.0625]])
  let photos = analyses.map { photo($0.photoID) }

  let grouped = await Grouping.distancesAndClusters(
    of: photos, from: analyses, settings: GroupingSettings())

  #expect(
    Set(grouped.distances) == [
      PhotoPair("photo-1", "photo-2", distance: 0.5),
      PhotoPair("photo-2", "photo-3", distance: 0.003_906_25),
    ])
  #expect(grouped.clusters.map(\.id) == [["photo-2", "photo-3"]])
}

@Test func noAnalysesHaveNoPair() {
  #expect(PhotoPair.pairs(of: [], atMost: highestDuplicateThreshold).isEmpty)
}

@Test func oneAnalysisHasNoPair() {
  #expect(
    PhotoPair.pairs(of: analyses(of: [[0.6, 0.8]]), atMost: highestDuplicateThreshold).isEmpty)
}

#if DEBUG
  @Test func anAnalysisAndItsCopyLieAtDistanceZeroOrAHairAbove() throws {
    let print = randomFeaturePrints(1, numbers: 768, in: 0..<0.07)[0]

    let pairs = PhotoPair.pairs(
      of: analyses(of: [print, print]), atMost: highestDuplicateThreshold)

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
    let analyses = analyses(
      of: randomFeaturePrints(2 * PhotoPair.photosPerBlock + 3, numbers: 8, in: 0..<0.6))

    let pairs = PhotoPair.pairs(of: analyses, atMost: highestDuplicateThreshold)

    let kept = Dictionary(
      pairs.map { (Unordered(photoIDs: [$0.first, $0.second]), $0.distance) },
      uniquingKeysWith: { first, _ in first })
    #expect(kept.count == pairs.count, "a pair comes twice")
    #expect(pairs.allSatisfy { $0.first != $0.second }, "a Photo pairs with itself")
    // A pair whose distance lies within a hair of the limit may fall on
    // either side of it, since the app's distances round otherwise.
    var mismatches: [String] = []
    var within = 0
    for (index, analysis) in analyses.enumerated() {
      for other in analyses.dropFirst(index + 1) {
        let distance = analysis.findings.featurePrint.distance(to: other.findings.featurePrint)
        let pair = Unordered(photoIDs: [analysis.photoID, other.photoID])
        if let keptDistance = kept[pair] {
          if abs(keptDistance.value - distance.value) > 1e-5
            || distance.value > highestDuplicateThreshold.value + 1e-5
          {
            mismatches.append("\(pair.photoIDs): \(keptDistance) kept, \(distance) between them")
          }
        } else if distance.value <= highestDuplicateThreshold.value - 1e-5 {
          mismatches.append("\(pair.photoIDs): \(distance) between them, not kept")
        }
        if distance <= highestDuplicateThreshold { within += 1 }
      }
    }
    #expect(mismatches.isEmpty, "\(mismatches.prefix(5))")
    #expect(within > 100_000)
  }
#endif
