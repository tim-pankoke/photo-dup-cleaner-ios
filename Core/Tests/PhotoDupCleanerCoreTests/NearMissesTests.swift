import Foundation
import PhotoDupCleanerCore
import Testing

// The Near Misses (spec 0001, Grouping) on Distances the tests choose, with
// the default settings unless a test says otherwise: the pairs of neighbours
// at least the Similar threshold of 0.5 apart and at most 0.2 above it, the
// 200 closest, closest first.

/// The Near Misses of the Photos, from the Distances given, with the grouping
/// settings given. Each Photo given a feature print has findings with it,
/// or, where none are given, every Photo has findings
/// (`findings(of:featurePrints:)`).
private func nearMisses(
  of photos: [Photo], _ distances: [PhotoPair], featurePrints: [Photo.ID: [Float]]? = nil,
  grouping: GroupingSettings = GroupingSettings()
) -> [PairWithTimeGap] {
  Grouping.nearMisses(
    of: photos, findings: findings(of: photos, featurePrints: featurePrints),
    distances: KeptDistances(pairs: distances), settings: grouping)
}

/// The Near Misses of two Photos taken half a minute apart, the Distance
/// given apart, with the grouping settings given.
private func nearMissesOfTwo(
  distance: Distance, grouping: GroupingSettings = GroupingSettings()
) -> [PairWithTimeGap] {
  nearMisses(
    of: [photo("first", takenSecondsLater: 0), photo("second", takenSecondsLater: 30)],
    [PhotoPair("first", "second", distance: distance)], grouping: grouping)
}

@Test func twoNeighboursAtExactlyTheDefaultSimilarThresholdOfHalfAreANearMiss() {
  #expect(nearMissesOfTwo(distance: 0.5).map(\.distance) == [0.5])
}

@Test func twoNeighboursJustUnderTheDefaultSimilarThresholdAreNoNearMiss() {
  #expect(nearMissesOfTwo(distance: 0.4999).isEmpty)
}

@Test func twoNeighboursAtExactlyTwoTenthsAboveTheDefaultSimilarThresholdAreANearMiss() {
  #expect(nearMissesOfTwo(distance: 0.7).map(\.distance) == [0.7])
}

@Test func twoNeighboursJustOverTwoTenthsAboveTheDefaultSimilarThresholdAreNoNearMiss() {
  #expect(nearMissesOfTwo(distance: 0.7001).isEmpty)
}

@Test(arguments: [(0.29, false), (0.3, true), (0.5, true), (0.5001, false)] as [(Distance, Bool)])
func underALowerSimilarThresholdTheNearMissesLieFromItToTwoTenthsAboveIt(
  distance: Distance, isANearMiss: Bool
) {
  let nearMisses = nearMissesOfTwo(
    distance: distance, grouping: GroupingSettings(similarThreshold: 0.3))

  #expect(nearMisses.map(\.distance) == (isANearMiss ? [distance] : []))
}

@Test func aNearMissHoldsBothPhotosTheEarlierFirstWithTheirDistanceAndTimeGap() {
  let photos = [photo("first", takenSecondsLater: 0), photo("second", takenSecondsLater: 30)]

  let nearMisses = nearMisses(of: photos, [PhotoPair("second", "first", distance: 0.6)])

  #expect(nearMisses.map(\.earlier) == [photos[0]])
  #expect(nearMisses.map(\.later) == [photos[1]])
  #expect(nearMisses.map(\.distance) == [0.6])
  #expect(nearMisses.map(\.timeGap) == [30])
}

@Test func twoPhotosTakenExactlyTheDefaultTimeWindowOfTwoMinutesApartAreANearMiss() {
  let nearMisses = nearMisses(
    of: [photo("first", takenSecondsLater: 0), photo("second", takenSecondsLater: 120)],
    [PhotoPair("first", "second", distance: 0.6)])

  #expect(nearMisses.count == 1)
}

@Test func twoPhotosTakenASecondMoreThanTheDefaultTimeWindowApartAreNoNearMiss() {
  let nearMisses = nearMisses(
    of: [photo("first", takenSecondsLater: 0), photo("second", takenSecondsLater: 121)],
    [PhotoPair("first", "second", distance: 0.6)])

  #expect(nearMisses.isEmpty)
}

@Test func aPhotoAndThe20thPhotoAfterItInCreationOrderAreANearMiss() {
  #expect(
    nearMisses(of: photosASecondApart(22), [PhotoPair("photo-0", "photo-20", distance: 0.6)])
      .count == 1)
}

@Test func aPhotoAndThe21stPhotoAfterItInCreationOrderAreNoNearMiss() {
  #expect(
    nearMisses(of: photosASecondApart(22), [PhotoPair("photo-0", "photo-21", distance: 0.6)])
      .isEmpty)
}

@Test func aPhotoWithoutAFeaturePrintIsInNoNearMiss() {
  let nearMisses = nearMisses(
    of: photosASecondApart(2), [PhotoPair("photo-0", "photo-1", distance: 0.6)],
    featurePrints: ["photo-0": [0.6, 0.8]])

  #expect(nearMisses.isEmpty)
}

/// Two screenshots taken ten seconds apart, the Distance of a Near Miss
/// apart.
private let twoScreenshots = (
  photos: [
    photo("screenshot-1", takenSecondsLater: 0, isScreenshot: true),
    photo("screenshot-2", takenSecondsLater: 10, isScreenshot: true),
  ],
  distances: [PhotoPair("screenshot-1", "screenshot-2", distance: 0.6)]
)

@Test func aScreenshotIsInNoNearMissByDefault() {
  #expect(nearMisses(of: twoScreenshots.photos, twoScreenshots.distances).isEmpty)
}

@Test func withScreenshotsGroupedAScreenshotIsInNearMissesLikeAnyPhoto() {
  let nearMisses = nearMisses(
    of: twoScreenshots.photos, twoScreenshots.distances,
    grouping: GroupingSettings(groupsScreenshots: true))

  #expect(nearMisses.map(\.id) == [["screenshot-1", "screenshot-2"]])
}

@Test func theNearMissesComeClosestFirst() {
  let nearMisses = nearMisses(
    of: photosASecondApart(4),
    [
      PhotoPair("photo-0", "photo-1", distance: 0.65),
      PhotoPair("photo-1", "photo-2", distance: 0.55),
      PhotoPair("photo-2", "photo-3", distance: 0.6),
    ])

  #expect(
    nearMisses.map(\.id) == [
      ["photo-1", "photo-2"], ["photo-2", "photo-3"], ["photo-0", "photo-1"],
    ]
  )
}

@Test func ofTwoNearMissesAsCloseTheOneWhoseEarlierPhotoComesFirstInCreationOrderComesFirst() {
  let nearMisses = nearMisses(
    of: photosASecondApart(3),
    [
      PhotoPair("photo-1", "photo-2", distance: 0.6),
      PhotoPair("photo-0", "photo-2", distance: 0.6),
      PhotoPair("photo-0", "photo-1", distance: 0.6),
    ])

  #expect(
    nearMisses.map(\.id) == [
      ["photo-0", "photo-1"], ["photo-0", "photo-2"], ["photo-1", "photo-2"],
    ]
  )
}

/// Pairs of Photos a second apart, each Photo with the next, `count` of
/// them, the first 0.5 apart and each one 0.0005 farther apart than the one
/// before, given farthest first: all within the band of the Near Misses.
private func pairsOfNeighbours(_ count: Int) -> (photos: [Photo], distances: [PhotoPair]) {
  (
    photosASecondApart(count + 1),
    (0..<count).reversed().map {
      PhotoPair("photo-\($0)", "photo-\($0 + 1)", distance: Distance(0.5 + Float($0) * 0.0005))
    }
  )
}

@Test func ofTwoHundredNearMissesEveryOneIsListed() {
  let (photos, distances) = pairsOfNeighbours(200)

  let nearMisses = nearMisses(of: photos, distances)

  #expect(nearMisses.count == 200)
  #expect(nearMisses.map(\.distance) == Array(distances.map(\.distance).reversed()))
}

@Test func ofTwoHundredAndOneNearMissesTheTwoHundredClosestAreListed() {
  let (photos, distances) = pairsOfNeighbours(201)

  let nearMisses = nearMisses(of: photos, distances)

  #expect(nearMisses.count == 200)
  #expect(nearMisses.map(\.distance) == Array(distances.map(\.distance).reversed().dropLast()))
  #expect(!nearMisses.contains { $0.id == ["photo-200", "photo-201"] })
}

@Test func photosWhosePairsLieOutsideTheBandHaveNoNearMiss() {
  let nearMisses = nearMisses(
    of: photosASecondApart(3),
    [PhotoPair("photo-0", "photo-1", distance: 0.3), PhotoPair("photo-1", "photo-2", distance: 1)])

  #expect(nearMisses.isEmpty)
}

@Test func anEmptyLibraryHasNoNearMisses() {
  #expect(nearMisses(of: [], []).isEmpty)
}
