import PhotoDupCleanerCore

/// The default thresholds of spec 0001 (Settings), on the squared scale of
/// ADR 0003, which the Stand-in analyzer and the Fixtures are built to hold.
enum DefaultThreshold {
  /// The Duplicate threshold.
  static let duplicate = GroupingSettings().duplicateThreshold
  /// The Similar threshold.
  static let similar = GroupingSettings().similarThreshold
}
