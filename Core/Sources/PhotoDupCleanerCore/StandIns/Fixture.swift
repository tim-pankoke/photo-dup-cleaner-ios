#if DEBUG
  /// A named set of generated Photos for the in-memory library, which unit
  /// tests and UI tests share. Each is built so that the default thresholds
  /// hold for it under the stand-in analyzer: copies lie closer than 0.10,
  /// different images farther than 0.5.
  public struct Fixture: Sendable {
    public let name: String
    public let photos: [GeneratedPhoto]
    /// How long the in-memory library takes for each thumbnail when the app
    /// runs on the fixture, so that a person, or a UI test, sees the Scan
    /// run. Unit tests run on it unpaced.
    public let pace: Duration

    /// Twelve different Photos, an hour apart, and two hidden ones. In the
    /// app, a Scan of them takes about three seconds.
    public static let small = Fixture(
      name: "small",
      photos: GeneratedPhoto.distinct(12, idPrefix: "small")
        + GeneratedPhoto.distinct(2, idPrefix: "small-hidden", firstSeed: 13).map { $0.hidden() },
      pace: .seconds(1))

    /// A library without a Photo.
    public static let empty = Fixture(name: "empty", photos: [], pace: .zero)

    public static let all = [small, empty]

    public static func named(_ name: String) -> Fixture? {
      all.first { $0.name == name }
    }
  }
#endif
