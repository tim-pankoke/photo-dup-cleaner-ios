/// Every setting of the app (spec 0001, Settings): what grouping takes
/// besides the Distances, and what ranking takes besides a Cluster's Photos
/// and their findings. Grouping takes them whole: it groups with the first,
/// and ranks each Cluster's Photos with the second, so that a setting added
/// to either leaves its signature as it is.
public struct Settings: Sendable, Hashable {
  public var grouping: GroupingSettings
  public var ranking: RankingSettings

  /// The settings given, by default those of spec 0001.
  public init(
    grouping: GroupingSettings = GroupingSettings(), ranking: RankingSettings = RankingSettings()
  ) {
    self.grouping = grouping
    self.ranking = ranking
  }
}

/// Where the Library Model keeps the settings, so that they outlive the app
/// (spec 0001, Settings).
public protocol SettingsStore: Sendable {
  /// The settings kept; nil where none are, as before the User first changed
  /// one.
  func settings() async throws -> Settings?

  /// Keeps the settings, in place of any kept before.
  func save(_ settings: Settings) async throws
}

extension Comparable {
  /// The value, or where it lies beyond the range, the nearest bound of it.
  func clamped(to range: ClosedRange<Self>) -> Self {
    min(max(self, range.lowerBound), range.upperBound)
  }
}
