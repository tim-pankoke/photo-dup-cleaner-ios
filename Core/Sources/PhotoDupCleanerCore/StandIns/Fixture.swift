#if DEBUG
  /// A named library of generated Photos for the Stand-ins, which unit tests
  /// and UI tests share. Each is built so that the default thresholds hold
  /// for it under the Stand-in analyzer: copies lie closer than the Duplicate
  /// threshold of 0.10, different images farther than the Similar threshold
  /// of 0.5.
  public struct Fixture: Sendable {
    public let name: String
    public let photos: [GeneratedPhoto]
    /// How long the in-memory library takes for each thumbnail when the app
    /// runs on the Fixture, so that a person, or a UI test, sees the Scan
    /// run. A unit test that launches the app on the Fixture takes this pace
    /// too; one that builds an in-memory library of its Photos runs unpaced.
    public let pace: Duration
    /// The Access the app starts with on the Fixture, unless a launch
    /// argument chooses another.
    public let access: LibraryAccess

    public init(
      name: String, photos: [GeneratedPhoto], pace: Duration, access: LibraryAccess = .full
    ) {
      self.name = name
      self.photos = photos
      self.pace = pace
      self.access = access
    }

    /// Twelve different Photos, an hour apart, and two hidden ones. In the
    /// app, a Scan of them takes about three seconds.
    public static let small = Fixture(
      name: "small",
      photos: GeneratedPhoto.distinct(12, idPrefix: "small")
        + GeneratedPhoto.distinct(2, idPrefix: "small-hidden", firstSeed: 13).map { $0.hidden() },
      pace: .seconds(1))

    /// A library too large to scan quickly: a hundred different Photos, an
    /// hour apart. In the app, a Scan of them takes about twelve seconds, so
    /// that a UI test can cancel it, or send the app to the background,
    /// mid-way.
    public static let large = Fixture(
      name: "large", photos: GeneratedPhoto.distinct(100, idPrefix: "large"),
      pace: .milliseconds(500))

    /// A library without a Photo.
    public static let empty = Fixture(name: "empty", photos: [], pace: .zero)

    /// Twelve different Photos, an hour apart, under limited Access: the User
    /// selected the first five. In the app, a Scan of them takes about two
    /// seconds.
    public static let limited = Fixture(
      name: "limited",
      photos: GeneratedPhoto.distinct(12, idPrefix: "limited").enumerated().map { index, photo in
        index < 5 ? photo.selected() : photo
      },
      pace: .seconds(1), access: .limited)

    public static let all = [small, large, empty, limited]

    public static func named(_ name: String) -> Fixture? {
      all.first { $0.name == name }
    }
  }
#endif
