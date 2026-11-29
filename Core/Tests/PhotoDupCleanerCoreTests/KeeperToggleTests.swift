import PhotoDupCleanerCore
import Testing

// What a toggle of a Photo's Keeper mark makes of a Cluster without a
// Decision (spec 0001, Decisions: Toggling a Keeper), on Clusters grouped
// from Distances the tests choose, without a Library Model. The Library
// Model's tests toggle in Clusters with a Decision too, and see it apply and
// saved (DecisionsTests.swift).

/// The one Duplicate Cluster of copies of a Photo, identified as given and
/// taken a day apart, each one less sharp than the one before, so that they
/// rank in the order given but for the favorites, those of `favorites`,
/// which rank first.
private func copies(_ ids: [Photo.ID], favorites: Set<Photo.ID> = []) throws -> Cluster {
  let clusters = Grouping.clusters(
    of: ids.enumerated().map { day, id in
      photo(id, takenDaysLater: Double(day), isFavorite: favorites.contains(id))
    },
    findings: Dictionary(
      uniqueKeysWithValues: ids.enumerated().map { place, id in
        (id, analysis(of: id, sharpness: Float(ids.count - place)).findings)
      }),
    distances: KeptDistances(pairs: pairs(of: ids).map { PhotoPair($0, $1, distance: 0.01) }),
    settings: Settings())
  try #require(clusters.count == 1)
  return try #require(clusters.first)
}

@Test func aToggleOfAPhotoThatIsNoKeeperDecidesOnTheClustersPhotosWithItBesideTheSuggestions()
  throws
{
  let cluster = try copies(["photo", "copy", "other copy"])
  try #require(cluster.suggestion.keepers == ["photo"])

  #expect(
    cluster.decisionToggling("copy")
      == .success(Decision(photoIDs: ["photo", "copy", "other copy"], keepers: ["photo", "copy"])))
}

@Test func aToggleOfTheLastKeeperIsRefused() throws {
  let cluster = try copies(["photo", "copy", "other copy"])

  #expect(cluster.decisionToggling("photo") == .failure(.lastKeeper))
}

@Test func aToggleOfAFavoriteIsRefusedThoughTheClusterKeepsAnother() throws {
  let cluster = try copies(
    ["photo", "favorite", "other favorite"], favorites: ["favorite", "other favorite"])
  try #require(cluster.suggestion.keepers == ["favorite", "other favorite"])

  #expect(cluster.decisionToggling("favorite") == .failure(.favorite))
}

@Test func aToggleOfAFavoriteThatIsTheLastKeeperIsRefusedAsAFavorite() throws {
  let cluster = try copies(["photo", "favorite"], favorites: ["favorite"])
  try #require(cluster.suggestion.keepers == ["favorite"])

  #expect(cluster.decisionToggling("favorite") == .failure(.favorite))
}

@Test func aToggleOfAPhotoThatIsNoneOfTheClustersDecidesNothing() throws {
  let cluster = try copies(["photo", "copy"])

  #expect(cluster.decisionToggling("another photo") == nil)
}
