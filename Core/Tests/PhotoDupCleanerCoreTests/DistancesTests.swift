import Foundation
import PhotoDupCleanerCore
import Testing

// The Distances the app keeps after a Scan (spec 0001, Distances): those of
// every pair of the Analyses' Photos at most a limit apart, computed from the
// feature prints' numbers in blocks, as matrix products, and those of each
// Photo with the next Photos taken within the widest time window of it.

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
  // A day apart, beyond the time window of each other.
  let photos = analyses.enumerated().map { photo($1.photoID, takenDaysLater: Double($0)) }

  let grouped = await Grouping.distancesAndClusters(
    of: photos, from: analyses, settings: GroupingSettings(), ranking: RankingSettings())

  #expect(
    Set(grouped.distances.pairs) == [
      PhotoPair("photo-1", "photo-2", distance: 0.5),
      PhotoPair("photo-2", "photo-3", distance: 0.003_906_25),
    ])
  #expect(grouped.clusters.map(\.id) == [["photo-2", "photo-3"]])
}

@Test func theAppKeepsTheFindingsOfTheAnalysesWithTheDistances() async {
  let analyses = analyses(of: [[0, 0], [0.5, 0.5]])
  let photos = analyses.map { photo($0.photoID) }

  let grouped = await Grouping.distancesAndClusters(
    of: photos, from: analyses, settings: GroupingSettings(), ranking: RankingSettings())

  #expect(
    grouped.distances.findings == [
      "photo-1": analyses[0].findings, "photo-2": analyses[1].findings,
    ])
}

/// The Distances the app keeps of the Photos given, from their Analyses
/// given, as the pairs of Photos they join.
private func keptPairs(of photos: [Photo], from analyses: [Analysis]) async -> [Set<Photo.ID>] {
  await Grouping.distancesAndClusters(
    of: photos, from: analyses, settings: GroupingSettings(), ranking: RankingSettings()
  )
  .distances.pairs.map { [$0.first, $0.second] }
}

/// Feature prints of `count` numbers, one for each of the Photos "photo-0"
/// on: the one at `position` along the axis of that number, which lies 2 from
/// each other, but those of the Photos `near` lie 0.828125 from that of
/// "photo-0", farther than the highest Duplicate threshold, within 1.2 of it,
/// and 1.53125 from each other.
private func featurePrints(_ count: Int, near: Set<Int> = []) -> [Photo.ID: [Float]] {
  Dictionary(
    uniqueKeysWithValues: (0..<count).map { position in
      var numbers = [Float](repeating: 0, count: count)
      if near.contains(position) {
        (numbers[0], numbers[position]) = (0.75, 0.875)
      } else {
        numbers[position] = 1
      }
      return ("photo-\(position)", numbers)
    })
}

/// The Analyses of the Photos given that have one of the feature prints given.
private func analyses(of photos: [Photo], _ featurePrints: [Photo.ID: [Float]]) -> [Analysis] {
  photos.compactMap { photo in
    featurePrints[photo.id].map { analysis(of: photo.id, featurePrint: $0) }
  }
}

@Test func theAppKeepsTheDistanceOfAPhotoAndThe20thPhotoAfterItAtMost1Point2Apart() async {
  let photos = photosASecondApart(22)

  let kept = await keptPairs(
    of: photos, from: analyses(of: photos, featurePrints(22, near: [20])))

  #expect(kept == [["photo-0", "photo-20"]])
}

@Test func theAppKeepsNoDistanceOfAPhotoAndThe21stPhotoAfterItOverTheHighestDuplicateThreshold()
  async
{
  let photos = photosASecondApart(22)

  #expect(
    await keptPairs(of: photos, from: analyses(of: photos, featurePrints(22, near: [21])))
      .isEmpty)
}

/// Two Photos taken the given seconds apart, "photo-0" and "photo-1", and
/// their Analyses, whose feature prints lie the given Distance apart.
private func twoPhotos(takenSecondsApart seconds: TimeInterval, distance: Float)
  -> (photos: [Photo], analyses: [Analysis])
{
  let photos = [
    photo("photo-0", takenSecondsLater: 0), photo("photo-1", takenSecondsLater: seconds),
  ]
  return (photos, analyses(of: photos, ["photo-0": [0], "photo-1": [distance.squareRoot()]]))
}

@Test func theAppKeepsTheDistanceOfTwoPhotosTakenExactlyTheWidestTimeWindowOfTenMinutesApart()
  async
{
  let (photos, analyses) = twoPhotos(takenSecondsApart: 600, distance: 0.828125)

  #expect(await keptPairs(of: photos, from: analyses) == [["photo-0", "photo-1"]])
}

@Test func theAppKeepsNoDistanceOfTwoPhotosTakenASecondMoreThanTenMinutesApart() async {
  let (photos, analyses) = twoPhotos(takenSecondsApart: 601, distance: 0.828125)

  #expect(await keptPairs(of: photos, from: analyses).isEmpty)
}

@Test func theAppKeepsTheDistanceOfTwoPhotosTakenAtOnceJustUnder1Point2Apart() async {
  let (photos, analyses) = twoPhotos(takenSecondsApart: 0, distance: 1.1999)

  #expect(await keptPairs(of: photos, from: analyses) == [["photo-0", "photo-1"]])
}

@Test func theAppKeepsNoDistanceOfTwoPhotosTakenAtOnceJustOver1Point2Apart() async {
  let (photos, analyses) = twoPhotos(takenSecondsApart: 0, distance: 1.2001)

  #expect(await keptPairs(of: photos, from: analyses).isEmpty)
}

@Test func theAppKeepsTheDistanceOfTwoPhotosTakenAtOnceUnderTheHighestDuplicateThresholdOnce()
  async
{
  let (photos, analyses) = twoPhotos(takenSecondsApart: 0, distance: 0.25)

  #expect(await keptPairs(of: photos, from: analyses) == [["photo-0", "photo-1"]])
}

/// The Distances the app keeps of 22 Photos a second apart, of which only
/// "photo-0" and the one at `position` have an Analysis, as where the others
/// could not be analyzed or a Scan stopped before them, 0.828125 apart.
private func keptPairsOfTheFirstPhotoAndThePhoto(at position: Int) async -> [Set<Photo.ID>] {
  let photos = photosASecondApart(22)
  let featurePrints = featurePrints(22, near: [position]).filter {
    ["photo-0", "photo-\(position)"].contains($0.key)
  }
  return await keptPairs(of: photos, from: analyses(of: photos, featurePrints))
}

@Test
func theAppKeepsTheDistanceOfAPhotoAndThe20thPhotoAfterItThoughThePhotosBetweenHaveNoAnalysis()
  async
{
  #expect(await keptPairsOfTheFirstPhotoAndThePhoto(at: 20) == [["photo-0", "photo-20"]])
}

@Test
func theAppKeepsNoDistanceOfAPhotoAndThe21stPhotoAfterItThoughThePhotosBetweenHaveNoAnalysis()
  async
{
  #expect(await keptPairsOfTheFirstPhotoAndThePhoto(at: 21).isEmpty)
}

@Test func theAppKeepsTheDistanceOfAPhotoAndTheNextAfter20ScreenshotsForScreenshotsLeftOut()
  async
{
  let photos = photosASecondApart(22, screenshots: Set(1...20))

  let kept = await keptPairs(of: photos, from: analyses(of: photos, featurePrints(22, near: [21])))

  #expect(kept == [["photo-0", "photo-21"]])
}

@Test
func theAppKeepsTheDistanceOfAPhotoAndAScreenshotAmongThe20PhotosAfterItForScreenshotsGrouped()
  async
{
  let photos = photosASecondApart(2, screenshots: [1])

  let kept = await keptPairs(of: photos, from: analyses(of: photos, featurePrints(2, near: [1])))

  #expect(kept == [["photo-0", "photo-1"]])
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
