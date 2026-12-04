import Foundation
import PhotoDupCleanerCore

/// Two Photo Groups of Photos that differ in every value the store keeps of
/// one, as grouping finds them from made-up Distances: a favorite, an edited
/// Photo and a screenshot of one moment, each of its own pixel size and
/// score; and a Photo the library gave no creation date, with its copy,
/// saved later.
let photoGroupsOfEveryKind: [PhotoGroup] = {
  let taken = Date(timeIntervalSince1970: 1_780_308_000)
  let photos = [
    Photo(
      id: "favorite", creationDate: taken, modificationDate: taken,
      pixelSize: PixelSize(width: 4032, height: 3024), isFavorite: true),
    Photo(
      id: "edited", creationDate: taken + 30, modificationDate: taken + 86_400.25,
      pixelSize: PixelSize(width: 1600, height: 1200), isEdited: true),
    Photo(
      id: "screenshot", creationDate: taken + 60, modificationDate: nil,
      pixelSize: PixelSize(width: 1179, height: 2556), isScreenshot: true),
    Photo(
      id: "undated", creationDate: nil, modificationDate: nil,
      pixelSize: PixelSize(width: 640, height: 480)),
    Photo(
      id: "copy", creationDate: taken + 365 * 86_400, modificationDate: nil,
      pixelSize: PixelSize(width: 400, height: 300)),
  ]
  let analyses = zip(photos, [0.004, 0.001, 0.002, 0.003, 0.005] as [Float]).map {
    analysis(of: $0.id, sharpness: $1)
  }
  return Grouping.photoGroups(
    of: photos, findings: findings(of: analyses),
    distances: KeptDistances(pairs: [
      PhotoPair("favorite", "edited", distance: 0.12),
      PhotoPair("favorite", "screenshot", distance: 0.14),
      PhotoPair("edited", "screenshot", distance: 0.16),
      PhotoPair("undated", "copy", distance: 0.05),
    ]),
    settings: Settings(grouping: GroupingSettings(groupsScreenshots: true)))
}()
