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
