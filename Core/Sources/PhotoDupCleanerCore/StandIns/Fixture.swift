#if DEBUG
  import Foundation

  /// A named library of generated Photos for the Stand-ins, which unit tests
  /// and UI tests share. Each is built so that the default thresholds hold
  /// for its Photos that the Stand-in analyzer can analyze: copies lie closer
  /// than the Duplicate threshold of 0.10, different images farther than the
  /// Similar threshold of 0.5.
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

    init(name: String, photos: [GeneratedPhoto], pace: Duration, access: LibraryAccess = .full) {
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
    /// that it can be watched as it runs; a UI test holds it mid-way, with
    /// `--hold-after`, to cancel it or send the app to the background.
    public static let large = Fixture(
      name: "large", photos: GeneratedPhoto.distinct(100, idPrefix: "large"),
      pace: .milliseconds(500))

    /// A library without a Photo.
    public static let empty = Fixture(name: "empty", photos: [], pace: .zero)

    /// Twelve different Photos, an hour apart, of which a Scan can analyze
    /// ten: two of those are only in iCloud Photos, so that their thumbnails
    /// come only with network access. Of the other two, the first two of
    /// all, one shows a single gray level, which the Stand-in analyzer cannot
    /// analyze, and one is only in iCloud while the iPhone is offline, so
    /// that its thumbnail does not come even so. In the app, a Scan of them
    /// takes about four seconds; held once it is done with four, with
    /// `--hold-after 4`, it could not analyze two of them and fetched one
    /// from iCloud.
    public static let failingAndICloud = Fixture(
      name: "failing-and-icloud",
      photos: GeneratedPhoto.distinct(12, idPrefix: "failing-and-icloud").enumerated().map {
        index, photo in
        switch index + 1 {
        case 1: photo.unanalyzable()
        case 2: photo.unavailable()
        case 3, 7: photo.onlyInICloud()
        default: photo
        }
      },
      pace: .seconds(1))

    /// Twelve different Photos, an hour apart, under limited Access: the User
    /// selected the first five. In the app, a Scan of them takes about two
    /// seconds.
    public static let limited = Fixture(
      name: "limited",
      photos: GeneratedPhoto.distinct(12, idPrefix: "limited").enumerated().map { index, photo in
        index < 5 ? photo.selected() : photo
      },
      pace: .seconds(1), access: .limited)

    /// Six different Photos, an hour apart, and two copies of the second,
    /// saved again as from a messenger, each smaller: three months later at
    /// 1600 × 1200, and a year later at 400 × 300. A Scan groups the second
    /// and its copies into one Duplicate Cluster, and the rest into none. In
    /// the app, a Scan of them takes about two seconds.
    public static let copiesFarApart: Fixture = {
      let photos = GeneratedPhoto.distinct(6, idPrefix: "copies-far-apart")
      let copied = photos[1]
      let taken = copied.photo.creationDate
      return Fixture(
        name: "copies-far-apart",
        photos: photos + [
          copied.copy(
            id: "copies-far-apart-copy-1", savedAt: taken + 90 * 86_400,
            pixelSize: PixelSize(width: 1600, height: 1200)),
          copied.copy(
            id: "copies-far-apart-copy-2", savedAt: taken + 365 * 86_400,
            pixelSize: PixelSize(width: 400, height: 300)),
        ],
        pace: .seconds(1))
    }()

    public static let all = [small, large, empty, failingAndICloud, limited, copiesFarApart]

    public static func named(_ name: String) -> Fixture? {
      all.first { $0.name == name }
    }
  }
#endif
