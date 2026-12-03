import PhotoDupCleanerCore
import Testing

// What a toggle of a Photo's Keeper mark makes of a Photo Group without a
// Decision (spec 0001, Decisions: Toggling a Keeper), on Photo Groups grouped
// from Distances the tests choose, without a Library Model. The Library
// Model's tests toggle in Photo Groups with a Decision too, and see it apply
// and saved (DecisionsTests.swift).

/// The one Duplicate Photo Group of copies of a Photo, identified as given
/// and taken a day apart, each one less sharp than the one before, so that
/// they rank in the order given but for the favorites, those of `favorites`,
/// which rank first.
private func copies(_ ids: [Photo.ID], favorites: Set<Photo.ID> = []) throws -> PhotoGroup {
  let photoGroups = Grouping.photoGroupsAndNearMisses(
    of: ids.enumerated().map { day, id in
      photo(id, takenDaysLater: Double(day), isFavorite: favorites.contains(id))
    },
    findings: findings(
      of: ids.enumerated().map { place, id in
        analysis(of: id, sharpness: Float(ids.count - place))
      }),
    distances: KeptDistances(pairs: pairs(of: ids).map { PhotoPair($0, $1, distance: 0.01) }),
    settings: Settings()
  ).photoGroups
  try #require(photoGroups.count == 1)
  return try #require(photoGroups.first)
}

@Test func aToggleOfAPhotoThatIsNoKeeperDecidesOnThePhotoGroupsPhotosWithItBesideTheSuggestions()
  throws
{
  let photoGroup = try copies(["photo", "copy", "other copy"])
  try #require(photoGroup.suggestion.keepers == ["photo"])

  #expect(
    photoGroup.decisionToggling("copy")
      == .success(Decision(photoIDs: ["photo", "copy", "other copy"], keepers: ["photo", "copy"])))
}

@Test func aToggleOfTheLastKeeperIsRefused() throws {
  let photoGroup = try copies(["photo", "copy", "other copy"])

  #expect(photoGroup.decisionToggling("photo") == .failure(.lastKeeper))
}

@Test func aToggleOfAFavoriteIsRefusedThoughThePhotoGroupKeepsAnother() throws {
  let photoGroup = try copies(
    ["photo", "favorite", "other favorite"], favorites: ["favorite", "other favorite"])
  try #require(photoGroup.suggestion.keepers == ["favorite", "other favorite"])

  #expect(photoGroup.decisionToggling("favorite") == .failure(.favorite))
}

@Test func aToggleOfAFavoriteThatIsTheLastKeeperIsRefusedAsAFavorite() throws {
  let photoGroup = try copies(["photo", "favorite"], favorites: ["favorite"])
  try #require(photoGroup.suggestion.keepers == ["favorite"])

  #expect(photoGroup.decisionToggling("favorite") == .failure(.favorite))
}

@Test func aToggleOfAPhotoThatIsNoneOfThePhotoGroupsDecidesNothing() throws {
  let photoGroup = try copies(["photo", "copy"])

  #expect(photoGroup.decisionToggling("another photo") == nil)
}
