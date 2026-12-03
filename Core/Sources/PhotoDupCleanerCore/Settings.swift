/// Every setting of the app (spec 0001, Settings): what grouping takes
/// besides the Distances, and what ranking takes besides a Photo Group's
/// Photos and their findings. Grouping takes them whole: it groups with the
/// first, and ranks each Photo Group's Photos with the second, so that a
/// setting added to either leaves its signature as it is.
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

/// A setting that stays within the range of values it can take, stated once
/// where the setting is declared: a value beyond it, given at first or set
/// later, takes the nearest bound of it.
@propertyWrapper
public struct Clamped<Value: Comparable & Hashable & Sendable>: Hashable, Sendable {
  private var value: Value
  private let range: ClosedRange<Value>

  public init(wrappedValue: Value, _ range: ClosedRange<Value>) {
    self.range = range
    value = Self.clamped(wrappedValue, to: range)
  }

  /// The lowest value of the range, until one is set: for a setting
  /// declared without a value, which its type's initializer sets.
  public init(_ range: ClosedRange<Value>) {
    self.init(wrappedValue: range.lowerBound, range)
  }

  public var wrappedValue: Value {
    get { value }
    set { value = Self.clamped(newValue, to: range) }
  }

  /// The value, or where it lies beyond the range, the nearest bound of it.
  private static func clamped(_ value: Value, to range: ClosedRange<Value>) -> Value {
    min(max(value, range.lowerBound), range.upperBound)
  }
}
