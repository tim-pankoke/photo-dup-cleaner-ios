import PhotoDupCleanerCore

/// The Photo Groups and the Near Misses of the Photos, from the Distances
/// given, with the grouping settings given and the default ranking settings.
/// Each Photo given a feature print has findings with it, or, where none are
/// given, every Photo has findings with the same one
/// (`findings(of:featurePrints:)`).
func grouped(
  _ photos: [Photo], _ distances: [PhotoPair], featurePrints: [Photo.ID: [Float]]? = nil,
  grouping: GroupingSettings = GroupingSettings()
) -> PhotoGroupsAndNearMisses {
  Grouping.photoGroupsAndNearMisses(
    of: photos, findings: findings(of: photos, featurePrints: featurePrints),
    distances: KeptDistances(pairs: distances), settings: Settings(grouping: grouping))
}
