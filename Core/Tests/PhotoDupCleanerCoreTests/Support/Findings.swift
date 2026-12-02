import PhotoDupCleanerCore

/// The findings of made-up Analyses, by Photo, as grouping takes them beside
/// the Distances: of the Photos `analyzed`, or, where none are given, of
/// every Photo given.
func findings(of photos: [Photo], analyzed: Set<Photo.ID>? = nil) -> [Photo.ID: Analysis.Findings] {
  findings(of: (analyzed ?? Set(photos.map(\.id))).map { analysis(of: $0) })
}

/// The findings of the Analyses given, of one Photo each, by Photo, as
/// grouping takes them beside the Distances.
func findings(of analyses: [Analysis]) -> [Photo.ID: Analysis.Findings] {
  Dictionary(uniqueKeysWithValues: analyses.map { ($0.photoID, $0.findings) })
}
