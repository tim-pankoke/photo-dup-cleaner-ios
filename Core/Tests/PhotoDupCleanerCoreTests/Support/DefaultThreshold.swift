import PhotoDupCleanerCore

/// The thresholds of spec 0002 (Grouping and Settings), on the squared scale
/// of ADR 0003, which the Stand-in analyzer and the Fixtures are built to
/// hold.
enum DefaultThreshold {
  /// The Distance under which a Photo is a copy of another: 0.10.
  static let copy = GroupingSettings.copyThreshold
  /// The default similarity threshold: 0.18.
  static let similarity = GroupingSettings().similarityThreshold
}
