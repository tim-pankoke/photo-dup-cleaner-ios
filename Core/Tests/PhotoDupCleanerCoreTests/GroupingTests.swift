import PhotoDupCleanerCore
import Testing

// Grouping on distances the tests choose (spec 0001, Grouping), with the
// default settings unless a test says otherwise.

/// The Clusters of the Photos, from the distances given, with the settings
/// given.
private func clusters(
  of photos: [Photo], _ distances: [PhotoPair], settings: GroupingSettings = GroupingSettings()
) -> [Cluster] {
  Grouping.clusters(of: photos, distances: distances, settings: settings)
}

@Test func copiesOfAPhotoTakenAYearApartFormADuplicateCluster() {
  let photos = [photo("photo"), photo("copy", takenDaysLater: 365)]

  let clusters = clusters(of: photos, [PhotoPair("photo", "copy", distance: 0.01)])

  #expect(clusters.map(\.id) == [["photo", "copy"]])
  #expect(clusters.map(\.tier) == [.duplicate])
}

@Test func aChainOfPairsUnderTheThresholdFormsOneClusterThoughItsEndsLieFartherApart() {
  let photos = [photo("a"), photo("b", takenDaysLater: 1), photo("c", takenDaysLater: 2)]

  let clusters = clusters(
    of: photos,
    [
      PhotoPair("a", "b", distance: 0.06), PhotoPair("b", "c", distance: 0.07),
      PhotoPair("a", "c", distance: 0.2),
    ])

  #expect(clusters.map(\.id) == [["a", "b", "c"]])
  #expect(clusters.map(\.tier) == [.duplicate])
}

@Test func aPairJustUnderTheDefaultDuplicateThresholdOfTenHundredthsFormsACluster() {
  let clusters = clusters(
    of: [photo("a"), photo("b")], [PhotoPair("a", "b", distance: 0.0999)])

  #expect(clusters.map(\.id) == [["a", "b"]])
}

@Test func aPairAtExactlyTheDefaultDuplicateThresholdOfTenHundredthsFormsNone() {
  #expect(clusters(of: [photo("a"), photo("b")], [PhotoPair("a", "b", distance: 0.10)]).isEmpty)
}

@Test func aRaisedDuplicateThresholdJoinsAPairUnderIt() {
  let photos = [photo("a"), photo("b")]
  let pairs = [PhotoPair("a", "b", distance: 0.2)]

  #expect(clusters(of: photos, pairs).isEmpty)
  #expect(
    clusters(of: photos, pairs, settings: GroupingSettings(duplicateThreshold: 0.3)).map(\.id)
      == [["a", "b"]])
}

@Test func aPhotoJoinedToNoOtherFormsNoCluster() {
  let photos = [photo("a"), photo("b", takenDaysLater: 1), photo("alone", takenDaysLater: 2)]

  let clusters = clusters(
    of: photos, [PhotoPair("a", "b", distance: 0.01), PhotoPair("b", "alone", distance: 0.3)])

  #expect(clusters.map(\.id) == [["a", "b"]])
}

@Test func aPairWithAPhotoNotGivenJoinsNothing() {
  #expect(clusters(of: [photo("a"), photo("b")], [PhotoPair("a", "gone", distance: 0.01)]).isEmpty)
}

@Test func photosWithoutAPairFormNoCluster() {
  #expect(clusters(of: [photo("a"), photo("b")], []).isEmpty)
}

@Test func anEmptyLibraryHasNoClusters() {
  #expect(clusters(of: [], []).isEmpty)
}

@Test func theClustersComeNewestFirstByTheirEarliestPhoto() {
  // The older Cluster's latest Photo is the newest of all.
  let photos = [
    photo("older"), photo("newer", takenDaysLater: 10), photo("newer-copy", takenDaysLater: 11),
    photo("older-copy", takenDaysLater: 400),
  ]

  let clusters = clusters(
    of: photos,
    [
      PhotoPair("older", "older-copy", distance: 0.01),
      PhotoPair("newer", "newer-copy", distance: 0.01),
    ])

  #expect(clusters.map(\.id) == [["newer", "newer-copy"], ["older", "older-copy"]])
}

@Test func ofTwoClustersWhoseEarliestPhotosWereTakenAtOnceTheOneHandedOutLaterComesFirst() {
  let photos = [photo("a"), photo("b"), photo("b-copy"), photo("a-copy", takenDaysLater: 1)]

  let clusters = clusters(
    of: photos,
    [PhotoPair("a", "a-copy", distance: 0.01), PhotoPair("b", "b-copy", distance: 0.01)])

  #expect(clusters.map(\.id) == [["b", "b-copy"], ["a", "a-copy"]])
}
