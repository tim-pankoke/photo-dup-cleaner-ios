import PhotoDupCleanerCore

/// The findings of made-up Analyses, by Photo, as grouping takes them beside
/// the Distances: of each Photo given a feature print, with it; or, where no
/// feature prints are given, of every Photo given, each with the same
/// feature print. Only the Distances of a Photo Group's pairs, and so its
/// largest Distance, come from them.
func findings(of photos: [Photo], featurePrints: [Photo.ID: [Float]]? = nil) -> [Photo.ID:
  Analysis.Findings]
{
  let featurePrints =
    featurePrints ?? Dictionary(uniqueKeysWithValues: photos.map { ($0.id, [0.6, 0.8]) })
  return Dictionary(
    uniqueKeysWithValues: featurePrints.map { id, featurePrint in
      (id, analysis(of: id, featurePrint: featurePrint).findings)
    })
}

/// The findings of the Analyses given, of one Photo each, by Photo, as
/// grouping takes them beside the Distances.
func findings(of analyses: [Analysis]) -> [Photo.ID: Analysis.Findings] {
  Dictionary(uniqueKeysWithValues: analyses.map { ($0.photoID, $0.findings) })
}
