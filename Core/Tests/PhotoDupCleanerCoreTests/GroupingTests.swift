import Foundation
import PhotoDupCleanerCore
import Testing

// Grouping on Distances and dates the tests choose (spec 0002, Grouping),
// with the default settings unless a test says otherwise: a similarity
// threshold of 0.18, and screenshots left out. Photos taken a day apart lie
// beyond the time window of each other, so that they join only as copies.

/// The Photo Groups of the Photos, from the Distances given, with the
/// grouping settings given and the default ranking settings. The Photos
/// `analyzed` have findings, or, where none are given, every Photo has
/// (`findings(of:analyzed:)`).
private func photoGroups(
  of photos: [Photo], _ distances: [PhotoPair], analyzed: Set<Photo.ID>? = nil,
  grouping: GroupingSettings = GroupingSettings()
) -> [PhotoGroup] {
  Grouping.photoGroups(
    of: photos, findings: findings(of: photos, analyzed: analyzed),
    distances: KeptDistances(pairs: distances), settings: Settings(grouping: grouping))
}

// A link: two Photos closer than the similarity threshold and taken at most
// 120 seconds apart, or closer than 0.10 whenever they were taken.

/// The Photo Groups of two Photos, "first" and "second", taken the given
/// seconds apart, the given Distance apart, under the similarity threshold
/// given.
private func photoGroupsOfTwo(
  takenSecondsApart seconds: TimeInterval, distance: Distance,
  similarityThreshold: Distance = GroupingSettings().similarityThreshold
) -> [PhotoGroup] {
  photoGroups(
    of: [photo("first", takenSecondsLater: 0), photo("second", takenSecondsLater: seconds)],
    [PhotoPair("first", "second", distance: distance)],
    grouping: GroupingSettings(similarityThreshold: similarityThreshold))
}

@Test func twoShotsHalfAMinuteApartJustUnderTheDefaultSimilarityThresholdFormAPhotoGroup() {
  #expect(
    photoGroupsOfTwo(takenSecondsApart: 30, distance: 0.1799).map(\.id) == [["second", "first"]])
}

@Test func twoShotsHalfAMinuteApartAtTheDefaultSimilarityThresholdOf0Point18FormNone() {
  #expect(photoGroupsOfTwo(takenSecondsApart: 30, distance: 0.18).isEmpty)
}

@Test func twoShotsHalfAMinuteApartJustOverTheDefaultSimilarityThresholdFormNone() {
  #expect(photoGroupsOfTwo(takenSecondsApart: 30, distance: 0.1801).isEmpty)
}

@Test(arguments: [(0.2499, 1), (0.25, 0)] as [(Distance, Int)])
func aLooserSimilarityThresholdOf0Point25JoinsTwoShotsUnderItAlone(
  distance: Distance, photoGroupsFound: Int
) {
  #expect(
    photoGroupsOfTwo(takenSecondsApart: 30, distance: distance, similarityThreshold: 0.25).count
      == photoGroupsFound)
}

@Test func twoShotsTakenExactly120SecondsApartFormAPhotoGroup() {
  #expect(photoGroupsOfTwo(takenSecondsApart: 120, distance: 0.15).count == 1)
}

@Test func twoShotsTaken121SecondsApartFormNone() {
  #expect(photoGroupsOfTwo(takenSecondsApart: 121, distance: 0.15).isEmpty)
}

@Test func copiesSavedAYearApartJustUnder0Point10FormAPhotoGroup() {
  #expect(
    photoGroupsOfTwo(takenSecondsApart: 365 * 86_400, distance: 0.0999).map(\.id) == [
      ["second", "first"]
    ])
}

@Test func photosSavedAYearApart0Point10ApartAreNoCopiesAndFormNone() {
  #expect(photoGroupsOfTwo(takenSecondsApart: 365 * 86_400, distance: 0.10).isEmpty)
}

@Test func photosSavedAYearApartJustOver0Point10AreNoCopiesAndFormNone() {
  #expect(photoGroupsOfTwo(takenSecondsApart: 365 * 86_400, distance: 0.1001).isEmpty)
}

@Test func copiesSavedAYearApartFormAPhotoGroupUnderTheStrictestSimilarityThresholdToo() {
  #expect(
    photoGroupsOfTwo(
      takenSecondsApart: 365 * 86_400, distance: 0.0999,
      similarityThreshold: GroupingSettings.similarityThresholds.lowerBound
    ).count == 1)
}

@Test func theSameViewPhotographedAYearApartUnderTheSimilarityThresholdFormsNone() {
  #expect(photoGroupsOfTwo(takenSecondsApart: 365 * 86_400, distance: 0.15).isEmpty)
}

@Test func aPairGivenTheOtherWayRoundLinksItsPhotosToo() {
  let photos = [photo("first", takenSecondsLater: 0), photo("second", takenSecondsLater: 30)]

  #expect(
    photoGroups(of: photos, [PhotoPair("second", "first", distance: 0.15)]).map(\.id) == [
      ["second", "first"]
    ])
}

// Forming groups: the links closest first, each merging the Photo Groups of
// its two Photos where every Photo of one is similar to every Photo of the
// other.

/// Three shots of a series, "a", "b" and "c", taken half a minute apart in
/// that order.
private let threeShots = [
  photo("a", takenSecondsLater: 0), photo("b", takenSecondsLater: 30),
  photo("c", takenSecondsLater: 60),
]

@Test func threeShotsEachSimilarToEveryOtherFormOnePhotoGroup() {
  let photoGroups = photoGroups(
    of: threeShots,
    [
      PhotoPair("a", "b", distance: 0.12), PhotoPair("b", "c", distance: 0.13),
      PhotoPair("a", "c", distance: 0.17),
    ])

  #expect(photoGroups.map(\.id) == [["c", "b", "a"]])
}

@Test func aChainOfShotsWhoseEndsAreNotSimilarSplitsAndLeavesTheLastShotAlone() {
  let photoGroups = photoGroups(
    of: threeShots,
    [
      PhotoPair("a", "b", distance: 0.12), PhotoPair("b", "c", distance: 0.13),
      PhotoPair("a", "c", distance: 0.25),
    ])

  #expect(photoGroups.map(\.id) == [["b", "a"]])
}

@Test func aChainOfShotsWithoutTheDistanceOfItsEndsSplitsToo() {
  // Its ends lie farther apart than the Distances kept.
  let photoGroups = photoGroups(
    of: threeShots,
    [PhotoPair("a", "b", distance: 0.12), PhotoPair("b", "c", distance: 0.13)])

  #expect(photoGroups.map(\.id) == [["b", "a"]])
}

@Test func aLongerChainSplitsIntoPhotoGroupsOfShotsEachSimilarToEveryOther() {
  // Five shots, each close to the one before it, drifting away from the
  // first: the closest links join the first three, and the last two.
  let shots = (1...5).map { photo("shot-\($0)", takenSecondsLater: Double($0) * 20) }

  let photoGroups = photoGroups(
    of: shots,
    [
      PhotoPair("shot-1", "shot-2", distance: 0.03), PhotoPair("shot-2", "shot-3", distance: 0.05),
      PhotoPair("shot-3", "shot-4", distance: 0.10), PhotoPair("shot-4", "shot-5", distance: 0.16),
      PhotoPair("shot-1", "shot-3", distance: 0.14), PhotoPair("shot-2", "shot-4", distance: 0.27),
    ])

  #expect(photoGroups.map(\.id) == [["shot-5", "shot-4"], ["shot-3", "shot-2", "shot-1"]])
}

@Test func ofTwoPossibleGroupingsTheClosestLinkWins() {
  // "a" and "b" come first in creation order, "b" and "c" lie closer.
  let photoGroups = photoGroups(
    of: threeShots,
    [
      PhotoPair("a", "b", distance: 0.15), PhotoPair("b", "c", distance: 0.12),
      PhotoPair("a", "c", distance: 0.25),
    ])

  #expect(photoGroups.map(\.id) == [["c", "b"]])
}

@Test func ofTwoLinksAsCloseTheOneOfThePhotosTakenFirstWins() {
  let photoGroups = photoGroups(
    of: threeShots,
    [
      PhotoPair("b", "c", distance: 0.15), PhotoPair("a", "b", distance: 0.15),
      PhotoPair("a", "c", distance: 0.25),
    ])

  #expect(photoGroups.map(\.id) == [["b", "a"]])
}

@Test func ofTwoLinksAsCloseOfPhotosTakenAtOnceTheOneByTheLesserIdentifiersWins() {
  // Handed out with "b" first, as a library may hand out Photos taken at
  // once in any order.
  let photos = ["b", "a", "c"].map { photo($0, takenSecondsLater: 0) }

  let photoGroups = photoGroups(
    of: photos,
    [
      PhotoPair("b", "c", distance: 0.15), PhotoPair("a", "c", distance: 0.15),
      PhotoPair("a", "b", distance: 0.25),
    ])

  #expect(photoGroups.map(\.id) == [["a", "c"]])
}

/// Four shots of a series, "a" to "d", taken 20 seconds apart in that order,
/// of which "a" and "b" lie close together, and so do "c" and "d"; "b" and
/// "c" lie closer than the rest of the pairs between them, and "a" and "d"
/// as far apart as given.
private func photoGroupsOfTwoPairsOfShots(withTheirEndsApart distance: Distance) -> [PhotoGroup] {
  photoGroups(
    of: (0..<4).map { photo(["a", "b", "c", "d"][$0], takenSecondsLater: Double($0) * 20) },
    [
      PhotoPair("a", "b", distance: 0.05), PhotoPair("c", "d", distance: 0.06),
      PhotoPair("b", "c", distance: 0.11), PhotoPair("a", "c", distance: 0.15),
      PhotoPair("b", "d", distance: 0.16), PhotoPair("a", "d", distance: distance),
    ])
}

@Test func twoPhotoGroupsMergeWhereEveryPhotoOfOneIsSimilarToEveryPhotoOfTheOther() {
  #expect(
    photoGroupsOfTwoPairsOfShots(withTheirEndsApart: 0.17).map(\.id) == [["d", "c", "b", "a"]])
}

@Test func twoPhotoGroupsStayApartWhereOnePhotoOfOneIsNotSimilarToOneOfTheOther() {
  #expect(
    photoGroupsOfTwoPairsOfShots(withTheirEndsApart: 0.18).map(\.id) == [["d", "c"], ["b", "a"]])
}

@Test func aShotTakenMoreThan120SecondsAfterAnotherJoinsItsPhotoGroupThroughAShotBetween() {
  let photos = [
    photo("a", takenSecondsLater: 0), photo("b", takenSecondsLater: 100),
    photo("c", takenSecondsLater: 200),
  ]

  let photoGroups = photoGroups(
    of: photos,
    [
      PhotoPair("a", "b", distance: 0.12), PhotoPair("b", "c", distance: 0.13),
      PhotoPair("a", "c", distance: 0.15),
    ])

  #expect(photoGroups.map(\.id) == [["c", "b", "a"]])
}

@Test func twoShotsWithTwentyFivePhotosTakenBetweenThemFormAPhotoGroup() {
  // Spec 0001 joined a Photo to the next 20 alone.
  let between = (1...25).map { photo("between-\($0)", takenSecondsLater: Double($0) * 4) }
  let photos =
    [photo("first", takenSecondsLater: 0)] + between + [photo("last", takenSecondsLater: 120)]

  #expect(
    photoGroups(of: photos, [PhotoPair("first", "last", distance: 0.15)]).map(\.id) == [
      ["last", "first"]
    ])
}

/// Two shots of a series half a minute apart, 0.15 apart, and a copy of the
/// second saved a year later, 0.02 from it and the Distance given from the
/// first.
private func photoGroupsOfTwoShotsAndACopy(theCopyFromTheFirstShot distance: Distance)
  -> [PhotoGroup]
{
  photoGroups(
    of: [
      photo("shot-1", takenSecondsLater: 0), photo("shot-2", takenSecondsLater: 30),
      photo("copy-of-shot-2", takenDaysLater: 365),
    ],
    [
      PhotoPair("shot-1", "shot-2", distance: 0.15),
      PhotoPair("shot-2", "copy-of-shot-2", distance: 0.02),
      PhotoPair("shot-1", "copy-of-shot-2", distance: distance),
    ])
}

@Test func aCopySavedAYearLaterJoinsTheShotsOfItsPhotoSimilarToEachOfThem() {
  #expect(
    photoGroupsOfTwoShotsAndACopy(theCopyFromTheFirstShot: 0.16).map(\.id) == [
      ["copy-of-shot-2", "shot-2", "shot-1"]
    ])
}

@Test func aCopyNotSimilarToEveryShotTakesItsPhotoFromTheSeriesAsTheCloserLink() {
  #expect(
    photoGroupsOfTwoShotsAndACopy(theCopyFromTheFirstShot: 0.2).map(\.id) == [
      ["copy-of-shot-2", "shot-2"]
    ])
}

@Test func aPhotoSimilarToThePhotosOfTwoPhotoGroupsJoinsOneOfThemAtMost() {
  // Two series a minute apart, each of two shots, and a shot between them
  // that is similar to every shot of both: it joins the one it lies closest
  // to, and the other keeps its two shots.
  let photos = [
    photo("a-1", takenSecondsLater: 0), photo("a-2", takenSecondsLater: 10),
    photo("between", takenSecondsLater: 40),
    photo("b-1", takenSecondsLater: 70), photo("b-2", takenSecondsLater: 80),
  ]
  let pairs = [
    PhotoPair("a-1", "a-2", distance: 0.05), PhotoPair("b-1", "b-2", distance: 0.06),
    PhotoPair("between", "a-1", distance: 0.15), PhotoPair("between", "a-2", distance: 0.16),
    PhotoPair("between", "b-1", distance: 0.12), PhotoPair("between", "b-2", distance: 0.13),
  ]

  let photoGroups = photoGroups(of: photos, pairs)

  #expect(photoGroups.map(\.id) == [["b-2", "b-1", "between"], ["a-2", "a-1"]])
  let grouped = photoGroups.flatMap(\.id)
  #expect(grouped.count == Set(grouped).count, "a Photo is in two Photo Groups")
}

@Test func theSamePhotosAndDistancesInAnyOrderGiveTheSamePhotoGroups() throws {
  // A chain that splits, two links as close, and Photos taken at once.
  let photos = [
    photo("a"), photo("b"), photo("c", takenSecondsLater: 30), photo("d", takenSecondsLater: 60),
    photo("e", takenSecondsLater: 90), photo("copy-of-a", takenDaysLater: 365),
  ]
  let pairs = [
    PhotoPair("a", "b", distance: 0.12), PhotoPair("b", "c", distance: 0.12),
    PhotoPair("a", "c", distance: 0.2), PhotoPair("c", "d", distance: 0.15),
    PhotoPair("d", "e", distance: 0.15), PhotoPair("c", "e", distance: 0.17),
    PhotoPair("a", "copy-of-a", distance: 0.03), PhotoPair("b", "copy-of-a", distance: 0.13),
  ]
  let expected = photoGroups(of: photos, pairs).map(\.id)
  try #require(expected == [["copy-of-a", "a", "b"], ["e", "d", "c"]])

  for (reordered, reorderedPairs) in [
    (photos.reversed(), pairs.reversed()),
    (
      Array(photos[3...] + photos[..<3]),
      pairs.map { PhotoPair($0.second, $0.first, distance: $0.distance) }
    ),
    (photos.sorted { $0.id > $1.id }, Array(pairs[4...] + pairs[..<4])),
  ] as [([Photo], [PhotoPair])] {
    #expect(photoGroups(of: reordered, reorderedPairs).map(\.id) == expected)
  }
}

@Test func aPhotoJoinedToNoOtherFormsNoPhotoGroup() {
  let photos = [photo("a"), photo("b", takenDaysLater: 1), photo("alone", takenDaysLater: 2)]

  let photoGroups = photoGroups(
    of: photos, [PhotoPair("a", "b", distance: 0.01), PhotoPair("b", "alone", distance: 0.15)])

  #expect(photoGroups.map(\.id) == [["b", "a"]])
}

@Test func aPhotoWithoutAnAnalysisTakesNoPartInAnyPhotoGroup() {
  let photos = [photo("a", takenSecondsLater: 0), photo("b", takenSecondsLater: 1)]

  #expect(
    photoGroups(of: photos, [PhotoPair("a", "b", distance: 0.01)], analyzed: ["a"]).isEmpty)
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

// Screenshots take no part while their switch is off.

/// A Photo and a screenshot of it taken half a minute later, a copy of it.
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

  #expect(photoGroups.map(\.id) == [["screenshot-of-it", "photo"]])
}

/// Two shots of a series, and a screenshot of the first taken between them,
/// closer to the first than the second is, and not similar to the second.
private let twoShotsAndAScreenshotBetween = (
  photos: [
    photo("shot-1", takenSecondsLater: 0),
    photo("screenshot", takenSecondsLater: 10, isScreenshot: true),
    photo("shot-2", takenSecondsLater: 20),
  ],
  distances: [
    PhotoPair("shot-1", "screenshot", distance: 0.02),
    PhotoPair("shot-1", "shot-2", distance: 0.15),
    PhotoPair("screenshot", "shot-2", distance: 0.2),
  ]
)

@Test func aScreenshotLeftOutTakesNoShotFromItsSeries() {
  #expect(
    photoGroups(of: twoShotsAndAScreenshotBetween.photos, twoShotsAndAScreenshotBetween.distances)
      .map(\.id) == [["shot-2", "shot-1"]])
}

@Test func aScreenshotGroupedTakesAShotFromItsSeriesAsAnyPhotoWould() {
  let photoGroups = photoGroups(
    of: twoShotsAndAScreenshotBetween.photos, twoShotsAndAScreenshotBetween.distances,
    grouping: GroupingSettings(groupsScreenshots: true))

  #expect(photoGroups.map(\.id) == [["screenshot", "shot-1"]])
}

// The order: the Photo Groups by their newest Photo, and the Photos of each,
// newest first; of two taken at once, the lesser identifier first.

@Test func thePhotoGroupsComeNewestFirstByTheirNewestPhoto() {
  // The older Photo Group's copy is the newest Photo of all.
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

  #expect(photoGroups.map(\.id) == [["older-copy", "older"], ["newer-copy", "newer"]])
}

@Test func ofTwoPhotoGroupsWhoseNewestPhotosWereTakenAtOnceTheOneOfTheLesserIdentifierComesFirst() {
  let photos = [
    photo("b"), photo("a"), photo("b-copy", takenDaysLater: 1), photo("a-copy", takenDaysLater: 1),
  ]

  let photoGroups = photoGroups(
    of: photos,
    [PhotoPair("b", "b-copy", distance: 0.01), PhotoPair("a", "a-copy", distance: 0.01)])

  #expect(photoGroups.map(\.id) == [["a-copy", "a"], ["b-copy", "b"]])
}

@Test func thePhotosOfAPhotoGroupComeNewestFirstThoseTakenAtOnceByIdentifier() {
  let photos = [
    photo("first"), photo("taken-at-once-b", takenSecondsLater: 30),
    photo("taken-at-once-a", takenSecondsLater: 30), photo("last", takenSecondsLater: 60),
  ]
  let ids = photos.map(\.id)

  let photoGroups = photoGroups(
    of: photos, pairs(of: ids).map { PhotoPair($0, $1, distance: 0.05) })

  #expect(photoGroups.map(\.id) == [["last", "taken-at-once-a", "taken-at-once-b", "first"]])
}

@Test func aPhotoGroupsDateIsWhenItsNewestPhotoWasTaken() {
  // The copy saved a year later is the newest, though it is given second.
  let photos = [
    photo("photo"), photo("copy-a-year-later", takenDaysLater: 365),
    photo("copy-a-month-later", takenDaysLater: 30),
  ]

  let photoGroups = photoGroups(
    of: photos, pairs(of: photos.map(\.id)).map { PhotoPair($0, $1, distance: 0.01) })

  // 1 June 2027, 10:00 UTC.
  #expect(photoGroups.map(\.date) == [Date(timeIntervalSince1970: 1_811_844_000)])
}

// The Photo Group that the Photo Group screen shows for the Photo Group it
// opened on, of the Photo Groups grouped since.

/// The Photo Groups of copies taken a day apart, of each Photo Group's Photos
/// each pair 0.01 apart, newest first.
private func photoGroupsOfCopies(_ photoGroupPhotos: [[Photo.ID]]) -> [PhotoGroup] {
  let ids = photoGroupPhotos.flatMap { $0 }
  return photoGroups(
    of: ids.enumerated().map { photo($1, takenDaysLater: Double($0)) },
    photoGroupPhotos.flatMap { photos in pairs(of: photos).map { PhotoPair($0, $1, distance: 0.01) }
    })
}

@Test func thePhotoGroupSharingTheMostPhotosWithAPhotoGroupGroupedAgainAsItWasIsThatPhotoGroup() {
  let photoGroups = photoGroupsOfCopies([["a", "a-copy"], ["b", "b-copy"]])

  #expect(photoGroups.sharingTheMostPhotos(with: ["a-copy", "a"])?.id == ["a-copy", "a"])
}

@Test func thePhotoGroupSharingTheMostPhotosWithAPhotoGroupOneOfWhosePhotosIsGoneIsTheRestOfIt() {
  let photoGroups = photoGroupsOfCopies([["a", "a-copy-1"]])

  #expect(
    photoGroups.sharingTheMostPhotos(with: ["a-copy-2", "a-copy-1", "a"])?.id == ["a-copy-1", "a"])
}

@Test func thePhotoGroupSharingTheMostPhotosWithAPhotoGroupThatGainedAPhotoIsThePhotoGroupWithIt() {
  let photoGroups = photoGroupsOfCopies([["a", "a-copy-1", "a-copy-2"]])

  #expect(
    photoGroups.sharingTheMostPhotos(with: ["a-copy-1", "a"])?.id == ["a-copy-2", "a-copy-1", "a"])
}

@Test func aPhotoGroupSharingOnePhotoWithAnotherIsTheOneSharingTheMostWhereNoneSharesMore() {
  let photoGroups = photoGroupsOfCopies([["a", "a-copy"], ["b", "b-copy"]])

  #expect(photoGroups.sharingTheMostPhotos(with: ["c", "b"])?.id == ["b-copy", "b"])
}

@Test func ofAPhotoGroupSplitInTwoThePhotoGroupSharingTheMostPhotosWithItIsTheLargerPiece() throws {
  // The Photo Group was a to e, which x, now gone, held together: the
  // pieces come newest first, the smaller one first.
  let photoGroups = photoGroupsOfCopies([["a", "b", "c"], ["d", "e"]])
  try #require(photoGroups.map(\.id) == [["e", "d"], ["c", "b", "a"]])

  #expect(
    photoGroups.sharingTheMostPhotos(with: ["e", "d", "x", "c", "b", "a"])?.id == ["c", "b", "a"])
}

@Test func ofTwoPhotoGroupsSharingAsManyPhotosWithAnotherTheFirstSharesTheMost() throws {
  let photoGroups = photoGroupsOfCopies([["a", "b"], ["c", "d"]])
  try #require(photoGroups.map(\.id) == [["d", "c"], ["b", "a"]])

  #expect(photoGroups.sharingTheMostPhotos(with: ["d", "c", "b", "a"])?.id == ["d", "c"])
}

@Test func noPhotoGroupSharesTheMostPhotosWithAPhotoGroupNoneOfWhosePhotosIsInAPhotoGroup() {
  let photoGroups = photoGroupsOfCopies([["a", "a-copy"]])

  #expect(photoGroups.sharingTheMostPhotos(with: ["b-copy", "b"]) == nil)
}

@Test func noPhotoGroupSharesTheMostPhotosWithAPhotoGroupWhereThereIsNone() {
  #expect([PhotoGroup]().sharingTheMostPhotos(with: ["a-copy", "a"]) == nil)
}

// The Photo that the full-screen view shows of the Photo Group it follows:
// the one the User swiped to, or the Photo Group's newest once that one has
// left it.

@Test func ofAPhotoGroupThePhotoOrItsNewestIsThePhotoWhereItIsOneOfItsPhotos() throws {
  let photoGroup = try #require(photoGroupsOfCopies([["a", "a-copy-1", "a-copy-2"]]).first)

  #expect(photoGroup.photoOrItsNewest("a").id == "a")
}

@Test func ofAPhotoGroupThePhotoOrItsNewestIsItsNewestWhereThePhotoIsNoneOfItsPhotos() throws {
  let photoGroup = try #require(photoGroupsOfCopies([["a", "a-copy-1", "a-copy-2"]]).first)

  #expect(photoGroup.photoOrItsNewest("a-copy-3").id == "a-copy-2")
}
