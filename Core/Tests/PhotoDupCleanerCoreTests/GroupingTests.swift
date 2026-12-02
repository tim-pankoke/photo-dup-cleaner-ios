import Foundation
import PhotoDupCleanerCore
import Testing

// Grouping on Distances the tests choose (spec 0001, Grouping), with the
// default settings unless a test says otherwise. Photos taken a day apart lie
// beyond the time window of each other, so that they join only as Duplicates.

/// The Photo Groups of the Photos, from the Distances given, as
/// `grouped(_:_:featurePrints:grouping:)` groups them.
private func photoGroups(
  of photos: [Photo], _ distances: [PhotoPair], featurePrints: [Photo.ID: [Float]]? = nil,
  grouping: GroupingSettings = GroupingSettings()
) -> [PhotoGroup] {
  grouped(photos, distances, featurePrints: featurePrints, grouping: grouping).photoGroups
}

@Test func copiesOfAPhotoTakenAYearApartFormADuplicatePhotoGroup() {
  let photos = [photo("photo"), photo("copy", takenDaysLater: 365)]

  let photoGroups = photoGroups(of: photos, [PhotoPair("photo", "copy", distance: 0.01)])

  #expect(photoGroups.map(\.id) == [["photo", "copy"]])
  #expect(photoGroups.map(\.tier) == [.duplicate])
}

@Test func twoShotsOfASeriesTakenHalfAMinuteApartUnderTheSimilarThresholdFormASimilarPhotoGroup() {
  let photos = [photo("shot-1", takenSecondsLater: 0), photo("shot-2", takenSecondsLater: 30)]

  let photoGroups = photoGroups(of: photos, [PhotoPair("shot-1", "shot-2", distance: 0.3)])

  #expect(photoGroups.map(\.id) == [["shot-1", "shot-2"]])
  #expect(photoGroups.map(\.tier) == [.similar])
}

@Test func theSameViewPhotographedAYearApartIsNotSimilar() {
  let photos = [photo("view"), photo("view-a-year-later", takenDaysLater: 365)]

  #expect(photoGroups(of: photos, [PhotoPair("view", "view-a-year-later", distance: 0.3)]).isEmpty)
}

/// The Photo Groups of two Photos taken the given seconds apart, the given
/// Distance apart.
private func photoGroupsOfTwo(takenSecondsApart seconds: TimeInterval, distance: Distance)
  -> [PhotoGroup]
{
  photoGroups(
    of: [photo("first", takenSecondsLater: 0), photo("second", takenSecondsLater: seconds)],
    [PhotoPair("first", "second", distance: distance)])
}

@Test func twoPhotosTakenExactlyTheDefaultTimeWindowOfTwoMinutesApartAreSimilar() {
  #expect(photoGroupsOfTwo(takenSecondsApart: 120, distance: 0.3).map(\.tier) == [.similar])
}

@Test func twoPhotosTakenASecondMoreThanTheDefaultTimeWindowApartAreNot() {
  #expect(photoGroupsOfTwo(takenSecondsApart: 121, distance: 0.3).isEmpty)
}

@Test func aWiderTimeWindowJoinsPhotosTakenWithinIt() {
  let photos = [photo("first", takenSecondsLater: 0), photo("second", takenSecondsLater: 600)]
  let pairs = [PhotoPair("first", "second", distance: 0.3)]

  #expect(
    photoGroups(of: photos, pairs, grouping: GroupingSettings(timeWindow: 600)).map(\.tier)
      == [.similar])
}

@Test func twoPhotosTakenAtOnceJustUnderTheDefaultSimilarThresholdOfHalfAreSimilar() {
  #expect(photoGroupsOfTwo(takenSecondsApart: 0, distance: 0.4999).map(\.tier) == [.similar])
}

@Test func twoPhotosTakenAtOnceAtExactlyTheDefaultSimilarThresholdOfHalfAreNot() {
  #expect(photoGroupsOfTwo(takenSecondsApart: 0, distance: 0.5).isEmpty)
}

@Test func twoPhotosTakenAtOnceAtExactlyTheDefaultDuplicateThresholdAreSimilar() {
  #expect(photoGroupsOfTwo(takenSecondsApart: 0, distance: 0.10).map(\.tier) == [.similar])
}

@Test func aPhotoAndThe20thPhotoAfterItInCreationOrderAreSimilar() {
  let photoGroups = photoGroups(
    of: photosASecondApart(22), [PhotoPair("photo-0", "photo-20", distance: 0.3)])

  #expect(photoGroups.map(\.id) == [["photo-0", "photo-20"]])
  #expect(photoGroups.map(\.tier) == [.similar])
}

@Test func aPhotoAndThe21stPhotoAfterItInCreationOrderAreNot() {
  #expect(
    photoGroups(of: photosASecondApart(22), [PhotoPair("photo-0", "photo-21", distance: 0.3)])
      .isEmpty)
}

@Test func aPhotoAndThe21stPhotoAfterItInCreationOrderAreDuplicatesUnderTheDuplicateThreshold() {
  let photoGroups = photoGroups(
    of: photosASecondApart(22), [PhotoPair("photo-0", "photo-21", distance: 0.05)])

  #expect(photoGroups.map(\.tier) == [.duplicate])
}

@Test func aPhotoWithoutAFeaturePrintTakesNoPartInAnyPhotoGroup() {
  let photoGroups = photoGroups(
    of: photosASecondApart(2), [PhotoPair("photo-0", "photo-1", distance: 0.01)],
    featurePrints: ["photo-0": [0.6, 0.8]])

  #expect(photoGroups.isEmpty)
}

/// The Photo Groups of 22 Photos a second apart, of which only "photo-0" and
/// the one given have a feature print, as where the others could not be
/// analyzed or a Scan stopped before them, and lie the Distance given apart.
private func photoGroupsOfTheFirstPhotoAnd(_ other: Photo.ID, distance: Distance) -> [PhotoGroup] {
  photoGroups(
    of: photosASecondApart(22), [PhotoPair("photo-0", other, distance: distance)],
    featurePrints: ["photo-0": [0.6, 0.8], other: [0.6, 0.8]])
}

@Test func aPhotoAndThe20thPhotoAfterItAreSimilarThoughThePhotosBetweenHaveNoFeaturePrint() {
  let photoGroups = photoGroupsOfTheFirstPhotoAnd("photo-20", distance: 0.3)

  #expect(photoGroups.map(\.id) == [["photo-0", "photo-20"]])
  #expect(photoGroups.map(\.tier) == [.similar])
}

@Test func aPhotoAndThe21stPhotoAfterItAreNotSimilarThoughThePhotosBetweenHaveNoFeaturePrint() {
  #expect(photoGroupsOfTheFirstPhotoAnd("photo-21", distance: 0.3).isEmpty)
}

/// A Photo and a screenshot of it taken half a minute later, at a Distance
/// under the Duplicate threshold.
private let aPhotoAndAScreenshotOfIt = (
  photos: [
    photo("photo", takenSecondsLater: 0),
    photo("screenshot-of-it", takenSecondsLater: 30, isScreenshot: true),
  ],
  distances: [PhotoPair("photo", "screenshot-of-it", distance: 0.01)]
)

@Test func aScreenshotTakesNoPartInAnyPhotoGroupByDefault() {
  #expect(
    photoGroups(of: aPhotoAndAScreenshotOfIt.photos, aPhotoAndAScreenshotOfIt.distances).isEmpty)
}

@Test func withScreenshotsGroupedAScreenshotTakesPartLikeAnyPhoto() {
  let photoGroups = photoGroups(
    of: aPhotoAndAScreenshotOfIt.photos, aPhotoAndAScreenshotOfIt.distances,
    grouping: GroupingSettings(groupsScreenshots: true))

  #expect(photoGroups.map(\.id) == [["photo", "screenshot-of-it"]])
}

/// Two shots of a series a minute apart, and 20 screenshots taken between
/// them, so that the second shot is the 21st Photo after the first.
private let twoShotsWithTwentyScreenshotsBetween =
  [photo("shot-1", takenSecondsLater: 0)]
  + (1...20).map {
    photo("screenshot-\($0)", takenSecondsLater: TimeInterval($0), isScreenshot: true)
  } + [photo("shot-2", takenSecondsLater: 60)]

@Test func screenshotsTakeNoPartAmongTheNeighboursOfAPhotoByDefault() {
  let photoGroups = photoGroups(
    of: twoShotsWithTwentyScreenshotsBetween, [PhotoPair("shot-1", "shot-2", distance: 0.3)])

  #expect(photoGroups.map(\.id) == [["shot-1", "shot-2"]])
}

@Test func withScreenshotsGroupedTheyCountAmongTheNeighboursOfAPhoto() {
  let photoGroups = photoGroups(
    of: twoShotsWithTwentyScreenshotsBetween, [PhotoPair("shot-1", "shot-2", distance: 0.3)],
    grouping: GroupingSettings(groupsScreenshots: true))

  #expect(photoGroups.isEmpty)
}

@Test func aPairGivenTheOtherWayRoundJoinsAsSimilarToo() {
  let photoGroups = photoGroups(
    of: photosASecondApart(22), [PhotoPair("photo-20", "photo-0", distance: 0.3)])

  #expect(photoGroups.map(\.id) == [["photo-0", "photo-20"]])
  #expect(photoGroups.map(\.tier) == [.similar])
}

@Test func aPhotoGroupWithOneJoiningPairAtOrAboveTheDuplicateThresholdIsSimilar() {
  // Three shots of a series: the first two copies, the third only similar.
  let photos = [
    photo("shot-1", takenSecondsLater: 0), photo("shot-2", takenSecondsLater: 20),
    photo("shot-3", takenSecondsLater: 40),
  ]

  let photoGroups = photoGroups(
    of: photos,
    [
      PhotoPair("shot-1", "shot-2", distance: 0.02), PhotoPair("shot-2", "shot-3", distance: 0.3),
      PhotoPair("shot-1", "shot-3", distance: 0.6),
    ])

  #expect(photoGroups.map(\.id) == [["shot-1", "shot-2", "shot-3"]])
  #expect(photoGroups.map(\.tier) == [.similar])
}

@Test func aSimilarPairJoinsACopyTakenAYearLaterIntoItsSimilarPhotoGroup() {
  let photos = [
    photo("shot-1", takenSecondsLater: 0), photo("shot-2", takenSecondsLater: 30),
    photo("copy-of-shot-2", takenDaysLater: 365),
  ]

  let photoGroups = photoGroups(
    of: photos,
    [
      PhotoPair("shot-1", "shot-2", distance: 0.3),
      PhotoPair("shot-2", "copy-of-shot-2", distance: 0.01),
    ])

  #expect(photoGroups.map(\.id) == [["shot-1", "shot-2", "copy-of-shot-2"]])
  #expect(photoGroups.map(\.tier) == [.similar])
}

@Test func aChainOfPairsUnderTheThresholdFormsOnePhotoGroupThoughItsEndsLieFartherApart() {
  let photos = [photo("a"), photo("b", takenDaysLater: 1), photo("c", takenDaysLater: 2)]

  let photoGroups = photoGroups(
    of: photos,
    [
      PhotoPair("a", "b", distance: 0.06), PhotoPair("b", "c", distance: 0.07),
      PhotoPair("a", "c", distance: 0.2),
    ])

  #expect(photoGroups.map(\.id) == [["a", "b", "c"]])
  #expect(photoGroups.map(\.tier) == [.duplicate])
}

@Test func theLargestDistanceOfAChainIsThatOfItsEndsFromTheirFeaturePrints() {
  // Three shots along a line, each a quarter from the next, and the ends 1
  // apart: farther than any Distance grouping is given.
  let photos = [
    photo("shot-1", takenSecondsLater: 0), photo("shot-2", takenSecondsLater: 30),
    photo("shot-3", takenSecondsLater: 60),
  ]

  let photoGroups = photoGroups(
    of: photos,
    [PhotoPair("shot-1", "shot-2", distance: 0.25), PhotoPair("shot-2", "shot-3", distance: 0.25)],
    featurePrints: ["shot-1": [0, 0], "shot-2": [0.5, 0], "shot-3": [1, 0]])

  #expect(photoGroups.map(\.id) == [["shot-1", "shot-2", "shot-3"]])
  #expect(photoGroups.map(\.largestDistance) == [1])
}

@Test func theLargestDistanceOfTwoCopiesIsTheirDistance() {
  let photos = [photo("photo"), photo("copy", takenDaysLater: 365)]

  let photoGroups = photoGroups(
    of: photos, [PhotoPair("photo", "copy", distance: 0.0625)],
    featurePrints: ["photo": [0.5, 0.5], "copy": [0.5, 0.75]])

  #expect(photoGroups.map(\.largestDistance) == [0.0625])
}

@Test func aPhotoGroupOfTwoHasOnePairOfItsPhotosWithTheirDistanceAndTimeGap() throws {
  let photos = [photo("photo"), photo("copy", takenDaysLater: 365)]

  let photoGroups = photoGroups(
    of: photos, [PhotoPair("photo", "copy", distance: 0.01)],
    featurePrints: ["photo": [0.5, 0.5], "copy": [0.5, 0.75]])

  let pairs = try #require(photoGroups.first).pairsWithTimeGaps
  #expect(pairs.map { [$0.earlier.id, $0.later.id] } == [["photo", "copy"]])
  #expect(pairs.map(\.distance) == [0.0625])
  #expect(pairs.map(\.timeGap) == [365 * 86_400])
}

@Test func aPhotoGroupOfThreeHasThreePairsEachWithItsDistanceAndTimeGapEarlierPhotoFirst() throws {
  // Three shots along a line, half a minute apart, each a quarter from the
  // next, and the ends 1 apart.
  let photos = [
    photo("shot-1", takenSecondsLater: 0), photo("shot-2", takenSecondsLater: 30),
    photo("shot-3", takenSecondsLater: 60),
  ]

  let photoGroups = photoGroups(
    of: photos,
    [PhotoPair("shot-1", "shot-2", distance: 0.25), PhotoPair("shot-2", "shot-3", distance: 0.25)],
    featurePrints: ["shot-1": [0, 0], "shot-2": [0.5, 0], "shot-3": [1, 0]])

  let pairs = try #require(photoGroups.first).pairsWithTimeGaps
  #expect(
    pairs.map { [$0.earlier.id, $0.later.id] } == [
      ["shot-1", "shot-2"], ["shot-1", "shot-3"], ["shot-2", "shot-3"],
    ])
  #expect(pairs.map(\.distance) == [0.25, 1, 0.25])
  #expect(pairs.map(\.timeGap) == [30, 60, 30])
}

@Test func twoCopiesTakenAtOnceHaveATimeGapOfNothing() throws {
  let photoGroups = photoGroups(
    of: [photo("photo"), photo("copy")], [PhotoPair("photo", "copy", distance: 0.01)])

  #expect(try #require(photoGroups.first).pairsWithTimeGaps.map(\.timeGap) == [0])
}

@Test func aPairJustUnderTheDefaultDuplicateThresholdOfTenHundredthsFormsAPhotoGroup() {
  let photoGroups = photoGroups(
    of: [photo("a"), photo("b", takenDaysLater: 1)], [PhotoPair("a", "b", distance: 0.0999)])

  #expect(photoGroups.map(\.id) == [["a", "b"]])
}

@Test func aPairAtExactlyTheDefaultDuplicateThresholdOfTenHundredthsFormsNone() {
  #expect(
    photoGroups(
      of: [photo("a"), photo("b", takenDaysLater: 1)], [PhotoPair("a", "b", distance: 0.10)]
    )
    .isEmpty)
}

@Test func aRaisedDuplicateThresholdJoinsAPairUnderIt() {
  let photos = [photo("a"), photo("b", takenDaysLater: 1)]
  let pairs = [PhotoPair("a", "b", distance: 0.2)]

  #expect(photoGroups(of: photos, pairs).isEmpty)
  #expect(
    photoGroups(of: photos, pairs, grouping: GroupingSettings(duplicateThreshold: 0.3)).map(\.id)
      == [["a", "b"]])
}

@Test func aPhotoJoinedToNoOtherFormsNoPhotoGroup() {
  let photos = [photo("a"), photo("b", takenDaysLater: 1), photo("alone", takenDaysLater: 2)]

  let photoGroups = photoGroups(
    of: photos, [PhotoPair("a", "b", distance: 0.01), PhotoPair("b", "alone", distance: 0.3)])

  #expect(photoGroups.map(\.id) == [["a", "b"]])
}

@Test func aPairWithAPhotoNotGivenJoinsNothing() {
  #expect(
    photoGroups(of: [photo("a"), photo("b")], [PhotoPair("a", "gone", distance: 0.01)]).isEmpty)
}

@Test func photosWithoutAPairFormNoPhotoGroup() {
  #expect(photoGroups(of: [photo("a"), photo("b")], []).isEmpty)
}

@Test func anEmptyLibraryHasNoPhotoGroups() {
  #expect(photoGroups(of: [], []).isEmpty)
}

@Test func thePhotoGroupsComeNewestFirstByTheirEarliestPhoto() {
  // The older Photo Group's latest Photo is the newest of all.
  let photos = [
    photo("older"), photo("newer", takenDaysLater: 10), photo("newer-copy", takenDaysLater: 11),
    photo("older-copy", takenDaysLater: 400),
  ]

  let photoGroups = photoGroups(
    of: photos,
    [
      PhotoPair("older", "older-copy", distance: 0.01),
      PhotoPair("newer", "newer-copy", distance: 0.01),
    ])

  #expect(photoGroups.map(\.id) == [["newer", "newer-copy"], ["older", "older-copy"]])
}

@Test func similarAndDuplicatePhotoGroupsComeNewestFirstTogetherByTheirEarliestPhoto() {
  // A series between a Photo and its copy saved a year later, and another
  // series before them.
  let photos = [
    photo("first-shot-1", takenSecondsLater: 0), photo("first-shot-2", takenSecondsLater: 30),
    photo("photo", takenDaysLater: 1), photo("shot-1", takenDaysLater: 2),
    photo("shot-2", takenSecondsLater: 2 * 86_400 + 30), photo("copy", takenDaysLater: 365),
  ]

  let photoGroups = photoGroups(
    of: photos,
    [
      PhotoPair("first-shot-1", "first-shot-2", distance: 0.3),
      PhotoPair("photo", "copy", distance: 0.01), PhotoPair("shot-1", "shot-2", distance: 0.3),
    ])

  #expect(
    photoGroups.map(\.id) == [
      ["shot-1", "shot-2"], ["photo", "copy"], ["first-shot-1", "first-shot-2"],
    ])
  #expect(photoGroups.map(\.tier) == [.similar, .duplicate, .similar])
}

@Test func ofTwoPhotoGroupsWhoseEarliestPhotosWereTakenAtOnceTheOneHandedOutLaterComesFirst() {
  let photos = [photo("a"), photo("b"), photo("b-copy"), photo("a-copy", takenDaysLater: 1)]

  let photoGroups = photoGroups(
    of: photos,
    [PhotoPair("a", "a-copy", distance: 0.01), PhotoPair("b", "b-copy", distance: 0.01)])

  #expect(photoGroups.map(\.id) == [["b", "b-copy"], ["a", "a-copy"]])
}

// The Photo Group that the Photo Group screen shows for the Photo Group it
// opened on, of the Photo Groups grouped since.

/// The Photo Groups of copies taken a day apart, each Photo Group's Photos
/// joined one to the next, newest first.
private func photoGroupsOfCopies(_ photoGroupPhotos: [[Photo.ID]]) -> [PhotoGroup] {
  let ids = photoGroupPhotos.flatMap { $0 }
  return photoGroups(
    of: ids.enumerated().map { photo($1, takenDaysLater: Double($0)) },
    photoGroupPhotos.flatMap { photos in
      zip(photos, photos.dropFirst()).map { PhotoPair($0, $1, distance: 0.01) }
    })
}

@Test func thePhotoGroupSharingTheMostPhotosWithAPhotoGroupGroupedAgainAsItWasIsThatPhotoGroup() {
  let photoGroups = photoGroupsOfCopies([["a", "a-copy"], ["b", "b-copy"]])

  #expect(photoGroups.sharingTheMostPhotos(with: ["a", "a-copy"])?.id == ["a", "a-copy"])
}

@Test func thePhotoGroupSharingTheMostPhotosWithAPhotoGroupOneOfWhosePhotosIsGoneIsTheRestOfIt() {
  let photoGroups = photoGroupsOfCopies([["a", "a-copy-1"]])

  #expect(
    photoGroups.sharingTheMostPhotos(with: ["a", "a-copy-1", "a-copy-2"])?.id == ["a", "a-copy-1"])
}

@Test func thePhotoGroupSharingTheMostPhotosWithAPhotoGroupThatGainedAPhotoIsThePhotoGroupWithIt() {
  let photoGroups = photoGroupsOfCopies([["a", "a-copy-1", "a-copy-2"]])

  #expect(
    photoGroups.sharingTheMostPhotos(with: ["a", "a-copy-1"])?.id == ["a", "a-copy-1", "a-copy-2"])
}

@Test func aPhotoGroupSharingOnePhotoWithAnotherIsTheOneSharingTheMostWhereNoneSharesMore() {
  let photoGroups = photoGroupsOfCopies([["a", "a-copy"], ["b", "b-copy"]])

  #expect(photoGroups.sharingTheMostPhotos(with: ["b", "c"])?.id == ["b", "b-copy"])
}

@Test func ofAChainSplitInTwoThePhotoGroupSharingTheMostPhotosWithItIsTheLargerPiece() throws {
  // The chain was a to e, joined through x, which is gone: the pieces come
  // newest first, the smaller one first.
  let photoGroups = photoGroupsOfCopies([["a", "b", "c"], ["d", "e"]])
  try #require(photoGroups.map(\.id) == [["d", "e"], ["a", "b", "c"]])

  #expect(
    photoGroups.sharingTheMostPhotos(with: ["a", "b", "c", "x", "d", "e"])?.id == ["a", "b", "c"])
}

@Test func ofTwoPhotoGroupsSharingAsManyPhotosWithAnotherTheFirstSharesTheMost() throws {
  let photoGroups = photoGroupsOfCopies([["a", "b"], ["c", "d"]])
  try #require(photoGroups.map(\.id) == [["c", "d"], ["a", "b"]])

  #expect(photoGroups.sharingTheMostPhotos(with: ["a", "b", "c", "d"])?.id == ["c", "d"])
}

@Test func noPhotoGroupSharesTheMostPhotosWithAPhotoGroupNoneOfWhosePhotosIsInAPhotoGroup() {
  let photoGroups = photoGroupsOfCopies([["a", "a-copy"]])

  #expect(photoGroups.sharingTheMostPhotos(with: ["b", "b-copy"]) == nil)
}

@Test func noPhotoGroupSharesTheMostPhotosWithAPhotoGroupWhereThereIsNone() {
  #expect([PhotoGroup]().sharingTheMostPhotos(with: ["a", "a-copy"]) == nil)
}
