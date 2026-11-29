/// Two or more Photos that the app judges to show the same thing: Photos
/// joined by pairs close enough, directly or through others of them
/// (`Grouping`).
public struct Cluster: Sendable, Hashable, Identifiable {
  /// How close together a Cluster's Photos lie.
  public enum Tier: Sendable, Hashable {
    /// Every pair of its Photos that joins them lies under the Duplicate
    /// threshold: they count as the same picture.
    case duplicate
  }

  /// Its Photos, in creation order.
  public let photos: [Photo]
  public let tier: Tier

  /// The identifiers of its Photos, in creation order: no other Cluster holds
  /// any of them.
  public var id: [Photo.ID] {
    photos.map(\.id)
  }
}
