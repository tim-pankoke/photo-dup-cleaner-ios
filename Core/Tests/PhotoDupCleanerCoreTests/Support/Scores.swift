import PhotoDupCleanerCore

/// The score of each Photo of the Suggestion, by their identifiers.
func scores(of suggestion: Suggestion) -> [Photo.ID: Score] {
  Dictionary(uniqueKeysWithValues: suggestion.rankedPhotos.map { ($0.id, $0.score) })
}

/// Whether the score lies within rounding of the value expected: within
/// 1e-12 of it, since a sum of weighted components rounds in its last
/// digits.
func isClose(_ score: Score, to expected: Double) -> Bool {
  abs(score.value - expected) < 1e-12
}
