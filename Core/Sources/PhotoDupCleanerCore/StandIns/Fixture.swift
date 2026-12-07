#if DEBUG
  import Foundation

  /// A named library of generated Photos for the Stand-ins, which unit tests
  /// and UI tests share. Each, `thousands` aside, is built so that the
  /// thresholds hold for its Photos that the Stand-in analyzer can analyze:
  /// copies lie closer than the copy threshold of 0.10, the shots of a series
  /// between it and the default similarity threshold of 0.18, and different
  /// images farther than the loosest similarity threshold of 0.30.
  public struct Fixture: Sendable {
    public let name: String
    public let photos: [GeneratedPhoto]
    /// How long the in-memory library takes for each thumbnail when the app
    /// runs on the Fixture, so that a person, or a UI test, sees the Scan
    /// run. A unit test that launches the app on the Fixture takes this pace
    /// too; one that builds an in-memory library of its Photos runs unpaced.
    public let pace: Duration
    /// How long the in-memory library takes for each Original when the app
    /// runs on any Fixture, as iOS takes a while to fetch one from iCloud
    /// Photos, so that a person, or a UI test, sees the full-screen view's
    /// progress while it loads: long enough for a UI test to find it after
    /// its tap and keep a screenshot, on a slow CI runner too, and short
    /// enough to wait for, at each swipe to another Photo. `--original-pace`
    /// sets another.
    public static let originalPace = Duration.seconds(5)
    /// The Access the app starts with on the Fixture, unless a launch
    /// argument chooses another.
    public let access: LibraryAccess
    /// The Photos the in-memory library holds in place of `photos` once the
    /// app first left the foreground, as where the User changes the library
    /// in Photos while the app is away; nil where it holds `photos` all
    /// along.
    public let photosWhileAway: [GeneratedPhoto]?
    /// The Photos the in-memory library holds in place of those it holds
    /// once the app reads Photos by their identifiers, which it does only
    /// right before it asks to delete Photos, as where the User changes the
    /// library in Photos after the app last read it; nil where it holds them
    /// all along.
    public let photosBeforeDeleting: [GeneratedPhoto]?
    /// The User's Decisions that the app's store holds when the app launches
    /// on the Fixture with an empty store (`--empty-store`), so that the
    /// Photo Groups of its first Scan show as the User reviewed them; none
    /// for most.
    public let decisions: [Decision]

    init(
      name: String, photos: [GeneratedPhoto], pace: Duration, access: LibraryAccess = .full,
      photosWhileAway: [GeneratedPhoto]? = nil, photosBeforeDeleting: [GeneratedPhoto]? = nil,
      decisions: [Decision] = []
    ) {
      self.name = name
      self.photos = photos
      self.pace = pace
      self.access = access
      self.photosWhileAway = photosWhileAway
      self.photosBeforeDeleting = photosBeforeDeleting
      self.decisions = decisions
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

    /// A library of a person's size: eight thousand different Photos, an
    /// hour apart, for the words on a Scan of thousands. With no pace, a Scan
    /// analyzes them as fast as the Stand-ins can, and a UI test holds it once
    /// it is done with three thousand, with `--hold-after 3000`. Among so
    /// many images drawn from seeds, some lie closer together than the
    /// thresholds, so that no test goes by the Photo Groups of this Fixture.
    public static let thousands = Fixture(
      name: "thousands", photos: GeneratedPhoto.distinct(8_000, idPrefix: "thousands"), pace: .zero)

    /// A library without a Photo.
    public static let empty = Fixture(name: "empty", photos: [], pace: .zero)

    /// Twelve different Photos, an hour apart, of which a Scan can analyze
    /// ten: two of those are only in iCloud Photos, so that their thumbnails
    /// come only with network access. Of the other two, the first two of
    /// all, one shows a single gray level, which the Stand-in analyzer cannot
    /// analyze, and one is only in iCloud while the iPhone is offline, so
    /// that its thumbnail does not come even so. In the app, a Scan of them
    /// takes about four seconds; held once it is done with four, with
    /// `--hold-after 4`, it analyzed two of them and could not analyze two.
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
    /// and its copies into one Photo Group, the copy saved a year later
    /// first, and the rest into none.
    /// In the app, a Scan of them takes about two seconds.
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

    /// The Photos of the copies-far-apart Fixture, and a third copy of its
    /// second Photo, saved again two years after it at 800 × 600: the library
    /// once the User saved that copy too, or, after it, once they deleted the
    /// copy again. A Scan groups the second Photo and its three copies into
    /// one Photo Group, and the rest into none. Launched on the store of a
    /// Scan of either Fixture, the app finds each Photo the two share with
    /// its Analysis. In the app, a Scan of them takes about three seconds,
    /// and on the store of the copies-far-apart Fixture, one.
    public static let copiesFarApartWithAnotherCopy: Fixture = {
      let photos = copiesFarApart.photos
      let copied = photos[1]
      return Fixture(
        name: "copies-far-apart-with-another-copy",
        photos: photos + [
          copied.copy(
            id: "copies-far-apart-copy-3", savedAt: copied.photo.creationDate + 2 * 365 * 86_400,
            pixelSize: PixelSize(width: 800, height: 600))
        ],
        pace: .seconds(1))
    }()

    /// The copies-far-apart Fixture's Photos, until the app first leaves the
    /// foreground; from then on, those of the copies-far-apart-with-another-
    /// copy Fixture, as where the User saves a third copy of the second Photo
    /// while the app is away. After a complete Scan, the app's return finds
    /// the third copy, which the Check analyzes alone, at the Fixture's
    /// pace, and which joins the Photo Group of the second Photo and its
    /// copies. Held after the first eight Photos, with `--hold-after 8`, the
    /// Scan analyzes all of the eight, and the Check holds the third copy
    /// until the app leaves again.
    public static let copiesFarApartGainingACopyWhileAway = Fixture(
      name: "copies-far-apart-gaining-a-copy-while-away", photos: copiesFarApart.photos,
      pace: copiesFarApart.pace, photosWhileAway: copiesFarApartWithAnotherCopy.photos)

    /// The Photos of the copies-far-apart Fixture, its second Photo, the one
    /// copied, marked a favorite: the library once the User marked it a
    /// favorite in Photos, which leaves its modification date, and so its
    /// Analysis, as they are. A Scan groups the second Photo and its copies
    /// into one Photo Group, whose Keeper is the favorite, and the rest into
    /// none. Launched on the store of a Scan of the copies-far-apart Fixture,
    /// the app finds every Photo with its Analysis. In the app, a Scan of
    /// them takes about two seconds, and on the store of the copies-far-apart
    /// Fixture, none.
    public static let copiesFarApartWithAFavorite = Fixture(
      name: "copies-far-apart-with-a-favorite",
      photos: copiesFarApart.photos.enumerated().map { index, photo in
        index == 1 ? photo.changed(isFavorite: true) : photo
      },
      pace: .seconds(1))

    /// The Photos of the copies-far-apart Fixture while the iPhone is
    /// offline: it holds the copy saved a year later only as its thumbnail,
    /// as with "Optimize iPhone Storage", and iCloud Photos alone its
    /// Original, which so never comes. A Scan analyzes every Photo and groups
    /// them as of the copies-far-apart Fixture, that copy first, whose
    /// Original the full-screen view then fails to load. In the app, a Scan
    /// of them takes about two seconds.
    public static let copiesFarApartOffline = Fixture(
      name: "copies-far-apart-offline",
      photos: copiesFarApart.photos.map { photo in
        photo.photo.id == "copies-far-apart-copy-2" ? photo.originalUnavailable() : photo
      },
      pace: .seconds(1))

    /// Six different Photos, an hour apart; between the third and the
    /// fourth, ten minutes after the third, a series of four shots of one
    /// scene, taken half a minute apart, with a ball rolling across it; a
    /// shot of the same scene a year after the first shot; and a copy of the
    /// first Photo, saved again a month later at 1600 × 1200. Any two shots
    /// lie farther apart than the copy threshold of 0.10 and closer than the
    /// default similarity threshold of 0.18. Of the four shots of the series,
    /// the second lies from 0.14 to 0.17 from each other one, and the other
    /// three from 0.105 to 0.13 from one another: a similarity threshold of
    /// 0.14 joins those three alone, and the strictest, 0.10, none of the
    /// four. A Scan groups the four shots into one Photo Group, and the first
    /// Photo and its copy into another, the newer of the two by the copy, the
    /// shot a year later and the rest into none.
    /// In the app, a Scan of them takes about three seconds; held after the
    /// first seven Photos, with `--hold-after 7`, it has analyzed the shots
    /// of the series and not the copy.
    public static let series: Fixture = {
      let photos = GeneratedPhoto.distinct(6, idPrefix: "series")
      let scene = GeneratedImage(seed: 40)
      let started = photos[2].photo.creationDate + 600
      let shots = (1...4).map { number in
        GeneratedPhoto.taken(
          id: "series-shot-\(number)", at: started + Double(number - 1) * 30,
          image: scene.shot(number))
      }
      let copied = photos[0]
      return Fixture(
        name: "series",
        photos: photos + shots + [
          .taken(id: "series-shot-a-year-later", at: started + 365 * 86_400, image: scene.shot(5)),
          copied.copy(
            id: "series-copy", savedAt: copied.photo.creationDate + 30 * 86_400,
            pixelSize: PixelSize(width: 1600, height: 1200)),
        ],
        pace: .seconds(1))
    }()

    /// The series Fixture's Photos, until the app first leaves the foreground;
    /// from then on, those less the copy of the first Photo and the second
    /// shot of the series, as where the User deletes them in Photos while
    /// the app is away. On the app's return, the Photo Group of the first
    /// Photo and its copy is gone, and the series' Photo Group holds the
    /// first, third and fourth shots, which lie from 0.105 to 0.13 from one
    /// another, and so stay one Photo Group at the default similarity
    /// threshold of 0.18.
    public static let seriesChangingWhileAway = Fixture(
      name: "series-changing-while-away", photos: series.photos, pace: series.pace,
      photosWhileAway: series.photos.filter {
        !["series-copy", "series-shot-2"].contains($0.photo.id)
      })

    /// Four different Photos, an hour apart, a copy of the second, saved
    /// again a month later at 1600 × 1200, and three screenshots: one of the
    /// second Photo, taken a minute after it, and two of one screen, taken
    /// ten seconds apart an hour after the fourth Photo. Each screenshot lies
    /// closer than the copy threshold of 0.10 to what it shows, so that
    /// screenshots grouped would join the second Photo's Photo Group and form
    /// one of their own; screenshots left out, as by default, a Scan groups
    /// the second Photo and its copy into one Photo Group, and the rest into
    /// none. In the app, a Scan of them takes about two seconds.
    public static let screenshots: Fixture = {
      let photos = GeneratedPhoto.distinct(4, idPrefix: "screenshots")
      let copied = photos[1]
      let taken = copied.photo.creationDate
      let screen = GeneratedImage(seed: 50)
      let screenTaken = photos[3].photo.creationDate + 3_600
      return Fixture(
        name: "screenshots",
        photos: photos + [
          copied.copy(
            id: "screenshots-copy", savedAt: taken + 30 * 86_400,
            pixelSize: PixelSize(width: 1600, height: 1200)),
          .taken(
            id: "screenshots-screenshot-of-the-second", at: taken + 60, image: copied.image,
            pixelSize: GeneratedPhoto.screenSize, isScreenshot: true),
          .taken(
            id: "screenshots-screen-1", at: screenTaken, image: screen,
            pixelSize: GeneratedPhoto.screenSize, isScreenshot: true),
          .taken(
            id: "screenshots-screen-2", at: screenTaken + 10, image: screen,
            pixelSize: GeneratedPhoto.screenSize, isScreenshot: true),
        ],
        pace: .seconds(1))
    }()

    /// Six different Photos, an hour apart; two copies of the first, saved
    /// again and marked favorites: a day later at the same size, and two
    /// days later at 2016 × 1512; two copies of the second, saved again: a
    /// week later at the same size, and edited a day after that, and a month
    /// later at 1600 × 1200, and marked a favorite; and ten minutes after the
    /// fourth Photo, a series of three shots of one scene, taken half a
    /// minute apart, of which the third is edited.
    ///
    /// A Scan groups the second Photo and its copies into one Photo Group,
    /// the newest by its favorite copy, whose Keeper is the favorite: it ranks
    /// first, then the edited copy, then the second Photo, the reverse of
    /// their creation order, though the favorite, the smallest, scores
    /// lowest. It groups the first Photo and its copies into one Photo Group,
    /// the next by its smaller copy, whose Keepers are both favorites, ranked
    /// by their scores, ahead of the first Photo, which scores higher than
    /// the smaller of them. It groups the shots into one Photo Group, the
    /// oldest, whose Keeper is the edited shot, though it scores lowest of
    /// them. It groups the rest into none. In the app, a Scan of them takes
    /// about four seconds.
    public static let favoritesAndEdited: Fixture = {
      let photos = GeneratedPhoto.distinct(6, idPrefix: "favorites-and-edited")
      let first = photos[0]
      let firstTaken = first.photo.creationDate
      let copied = photos[1]
      let taken = copied.photo.creationDate
      let scene = GeneratedImage(seed: 40)
      let started = photos[3].photo.creationDate + 600
      let shots = (1...3).map { number in
        let shot = GeneratedPhoto.taken(
          id: "favorites-and-edited-shot-\(number)", at: started + Double(number - 1) * 30,
          image: scene.shot(number))
        return number == 3 ? shot.edited() : shot
      }
      return Fixture(
        name: "favorites-and-edited",
        photos: photos + [
          first.copy(
            id: "favorites-and-edited-favorite-copy", savedAt: firstTaken + 86_400,
            pixelSize: first.photo.pixelSize
          ).changed(isFavorite: true),
          first.copy(
            id: "favorites-and-edited-smaller-favorite-copy", savedAt: firstTaken + 2 * 86_400,
            pixelSize: PixelSize(width: 2016, height: 1512)
          ).changed(isFavorite: true),
          copied.copy(
            id: "favorites-and-edited-edited", savedAt: taken + 7 * 86_400,
            pixelSize: copied.photo.pixelSize
          ).edited(after: 86_400),
          copied.copy(
            id: "favorites-and-edited-favorite", savedAt: taken + 30 * 86_400,
            pixelSize: PixelSize(width: 1600, height: 1200)
          ).changed(isFavorite: true),
        ] + shots,
        pace: .seconds(1))
    }()

    /// Three different Photos, an hour apart, and ten minutes after the
    /// second, a series of five shots taken 20 seconds apart, while the view
    /// turned from one scene to another (`GeneratedImage.fading(into:by:)`):
    /// a chain, in which each shot lies within 0.17 of the shot before it, so
    /// that through those pairs all five would join, as spec 0001 joined
    /// them. But the fourth shot lies farther than the default similarity
    /// threshold of 0.18 from the first two, and farther than the loosest,
    /// 0.30, from the first, while the first three lie within 0.15 of one
    /// another, and the last two within 0.17 of each other. So a Scan groups
    /// the first three into one Photo Group and the last two into another,
    /// the newer, and the rest into none. In the app, a Scan of them takes
    /// about two seconds.
    public static let seriesWithAChain: Fixture = {
      let photos = GeneratedPhoto.distinct(3, idPrefix: "series-with-a-chain")
      let (scene, nextScene) = (GeneratedImage(seed: 64), GeneratedImage(seed: 65))
      let started = photos[1].photo.creationDate + 600
      let shots = (1...5).map { number in
        GeneratedPhoto.taken(
          id: "series-with-a-chain-shot-\(number)", at: started + Double(number - 1) * 20,
          image: scene.fading(into: nextScene, by: 0.2 * CGFloat(number - 1)))
      }
      return Fixture(name: "series-with-a-chain", photos: photos + shots, pace: .seconds(1))
    }()

    /// The favorites-and-edited Fixture's Photos, of whose three Photo
    /// Groups the User reviewed two with Done, which the store holds as
    /// their Decisions, as Done makes them: the newest, of the second Photo
    /// and its two copies, keeping its favorite copy alone, and the oldest,
    /// of the series of three shots, keeping its edited shot alone, as their
    /// Suggestions do. The User has yet to review the Photo Group of the
    /// first Photo and its two favorite copies. A Deletion deletes four
    /// Photos, the second Photo, its edited copy and the first two shots,
    /// and two stay: the favorite copy and the edited shot. In the app, a
    /// Scan of them takes about four seconds.
    public static let reviewed = Fixture(
      name: "reviewed", photos: favoritesAndEdited.photos, pace: favoritesAndEdited.pace,
      decisions: [
        reviewedDecision(
          on: [
            "favorites-and-edited-2", "favorites-and-edited-edited",
            "favorites-and-edited-favorite",
          ],
          keeping: ["favorites-and-edited-favorite"], of: favoritesAndEdited.photos),
        reviewedDecision(
          on: [
            "favorites-and-edited-shot-1", "favorites-and-edited-shot-2",
            "favorites-and-edited-shot-3",
          ],
          keeping: ["favorites-and-edited-shot-3"], of: favoritesAndEdited.photos),
      ])

    /// The reviewed Decision that Done makes on the Photos identified among
    /// those given, keeping those given: with when each of them was last
    /// modified, as the User reviewed them.
    private static func reviewedDecision(
      on photoIDs: Set<Photo.ID>, keeping keepers: Set<Photo.ID>, of photos: [GeneratedPhoto]
    ) -> Decision {
      let reviewed = photos.map(\.photo).filter { photoIDs.contains($0.id) }
      return Decision(
        photoIDs: photoIDs, keepers: keepers, isReviewed: true,
        modificationDatesAsReviewed: Dictionary(
          reviewed.map { ($0.id, $0.modificationDate) }, uniquingKeysWith: { $1 }))
    }

    /// The reviewed Fixture, whose second Photo the User marks a favorite
    /// after the app last read the library, so that right before it asks to
    /// delete, the app finds that a Photo it would delete became a favorite:
    /// it leaves the newest Photo Group out, which comes back for review, and
    /// deletes the first two shots of the series alone.
    public static let reviewedChangingBeforeDeleting = Fixture(
      name: "reviewed-changing-before-deleting", photos: reviewed.photos, pace: reviewed.pace,
      photosBeforeDeleting: reviewed.photos.map { photo in
        photo.photo.id == "favorites-and-edited-2" ? photo.changed(isFavorite: true) : photo
      },
      decisions: reviewed.decisions)

    /// The reviewed-changing-before-deleting Fixture, whose first shot the
    /// User deletes in Photos besides, so that right before it asks to
    /// delete, the app leaves both reviewed Photo Groups out, which come back
    /// for review, and finds nothing left to delete.
    public static let reviewedAllChangingBeforeDeleting = Fixture(
      name: "reviewed-all-changing-before-deleting", photos: reviewed.photos, pace: reviewed.pace,
      photosBeforeDeleting: reviewedChangingBeforeDeleting.photosBeforeDeleting?.filter {
        $0.photo.id != "favorites-and-edited-shot-1"
      },
      decisions: reviewed.decisions)

    /// The reviewed Fixture's Photos less the four that a Deletion deletes:
    /// the library once the User deleted them in the app, on which a UI test
    /// launches the app again, on the store the Deletion left, since the
    /// in-memory library of a new launch holds its Fixture's Photos again.
    public static let reviewedOnceDeleted = Fixture(
      name: "reviewed-once-deleted",
      photos: reviewed.photos.filter {
        ![
          "favorites-and-edited-2", "favorites-and-edited-edited", "favorites-and-edited-shot-1",
          "favorites-and-edited-shot-2",
        ].contains($0.photo.id)
      },
      pace: reviewed.pace)

    /// The reviewed Fixture's Photos and Decisions, and a new Photo,
    /// different from each, taken two months after the first of them, and so
    /// the newest, which `--hold-after 13` holds back the thumbnail of alone:
    /// the library once the User took a Photo since the review. A UI test
    /// cancels the first Scan, held there, so that the Photo Groups of the
    /// reviewed Photos show, and launches the app again on the store that
    /// Scan left, which analyzes nothing at launch after a cancelled Scan; so
    /// the next Scan, which analyzes the new Photo alone, runs while those
    /// Photo Groups show, and holds there again. A Scan groups the new Photo
    /// into no Photo Group.
    public static let reviewedWithANewPhoto = Fixture(
      name: "reviewed-with-a-new-photo",
      photos: reviewed.photos + [
        .taken(
          id: "reviewed-new-photo", at: GeneratedPhoto.firstDate + 60 * 86_400,
          image: GeneratedImage(seed: 7))
      ],
      pace: reviewed.pace, decisions: reviewed.decisions)

    /// The reviewed Fixture, of whose Photos the library knows every size,
    /// as PhotoKit may from iOS 27 on: the four that a Deletion deletes take
    /// 2.4, 3.1, 2.8 and 2.7 MB, so that the summary says that it frees about
    /// 11 MB, and every other Photo takes 2 MB. The others know no size, as
    /// PhotoKit before iOS 27.
    public static let reviewedWithSizes = Fixture(
      name: "reviewed-with-sizes",
      photos: reviewed.photos.map { $0.sized(sizesToDelete[$0.photo.id] ?? 2_000_000) },
      pace: reviewed.pace, decisions: reviewed.decisions)

    /// The reviewed-with-sizes Fixture, of whose Photos the library does not
    /// know the sizes of two of the four that a Deletion deletes, the edited
    /// copy of the second Photo and the second shot, so that the summary says
    /// that it frees at least 5.2 MB, the sizes of the other two.
    public static let reviewedWithSomeSizes = Fixture(
      name: "reviewed-with-some-sizes",
      photos: reviewedWithSizes.photos.map {
        ["favorites-and-edited-edited", "favorites-and-edited-shot-2"].contains($0.photo.id)
          ? $0.sized(nil) : $0
      },
      pace: reviewed.pace, decisions: reviewed.decisions)

    /// Eight different Photos, an hour apart, and a copy of each, saved again
    /// a week after it at 1600 × 1200, of whose eight Photo Groups, more than
    /// the screen holds, the User reviewed each with Done, keeping the Photo,
    /// as its Suggestion does, which the store holds as their Decisions. A
    /// Scan groups each Photo and its copy into one Photo Group, the newest
    /// by the copy of the eighth Photo, and a Deletion deletes the eight
    /// copies. In the app, a Scan of them takes about four seconds.
    public static let manyReviewed: Fixture = {
      let (photos, copies) = distinctWithACopyOfEach(8, idPrefix: "many-reviewed") { _ in
        7 * 86_400
      }
      return Fixture(
        name: "many-reviewed", photos: photos + copies, pace: .milliseconds(250),
        decisions: doneKeepingThePhoto(of: zip(photos, copies), among: photos + copies))
    }()

    /// That many different Photos, an hour apart, with the prefix given, and
    /// a copy of each, saved again at 1600 × 1200 as long after it as given
    /// for its number, from 1, with "-copy" before that number in its
    /// identifier, as "many-reviewed-copy-1".
    private static func distinctWithACopyOfEach(
      _ count: Int, idPrefix: String, savedAfter delay: (_ number: Int) -> TimeInterval
    ) -> (photos: [GeneratedPhoto], copies: [GeneratedPhoto]) {
      let photos = GeneratedPhoto.distinct(count, idPrefix: idPrefix)
      let copies = photos.enumerated().map { index, photo in
        photo.copy(
          id: "\(idPrefix)-copy-\(index + 1)", savedAt: photo.photo.creationDate + delay(index + 1),
          pixelSize: PixelSize(width: 1600, height: 1200))
      }
      return (photos, copies)
    }

    /// The reviewed Decisions that Done makes on each Photo and its copy
    /// given, among the Photos given, keeping the Photo, as its Suggestion
    /// does.
    private static func doneKeepingThePhoto(
      of pairs: some Sequence<(GeneratedPhoto, GeneratedPhoto)>, among photos: [GeneratedPhoto]
    ) -> [Decision] {
      pairs.map { photo, copy in
        reviewedDecision(
          on: [photo.photo.id, copy.photo.id], keeping: [photo.photo.id], of: photos)
      }
    }

    /// The series Fixture's Photos less the copy of its first Photo: the
    /// library once the User deleted the copy in Photos while the app was not
    /// running, on which a UI test launches the app again, on the store of a
    /// Scan of the series Fixture. The library check drops the Photo Group of
    /// the first Photo and its copy, left with one Photo, and keeps the
    /// series' Photo Group of four shots.
    public static let seriesLessTheCopy = Fixture(
      name: "series-less-the-copy",
      photos: series.photos.filter { $0.photo.id != "series-copy" }, pace: series.pace)

    /// Sixteen different Photos, an hour apart, a copy of each, saved again
    /// at 1600 × 1200 as many weeks after it as its number, and a new Photo,
    /// different from each, taken a year after the first, the newest. A Scan
    /// groups each Photo and its copy into one Photo Group, each of another
    /// day, newest first: from that of the sixteenth Photo, whose copy was
    /// saved sixteen weeks after it, to that of the first, a week after it;
    /// and the new Photo into none. The User reviewed the eight oldest with
    /// Done, keeping the Photo, as its Suggestion does, which the store holds
    /// as their Decisions: so the Similar Photos tab lists eight Photo Groups
    /// to review, and the Reviewed tab eight reviewed, each more than the
    /// screen holds. Held after the 32 older Photos, with `--hold-after 32`,
    /// a Scan analyzes all but the new Photo. In the app, a Scan of them takes
    /// about seven seconds.
    public static let manyPhotoGroups: Fixture = {
      let (photos, copies) = distinctWithACopyOfEach(16, idPrefix: "many-photo-groups") { number in
        Double(number) * 7 * 86_400
      }
      let new = GeneratedPhoto.taken(
        id: "many-photo-groups-new-photo", at: GeneratedPhoto.firstDate + 365 * 86_400,
        image: GeneratedImage(seed: 17))
      return Fixture(
        name: "many-photo-groups", photos: photos + copies + [new], pace: .milliseconds(200),
        decisions: doneKeepingThePhoto(of: zip(photos, copies).prefix(8), among: photos + copies))
    }()

    /// Five different Photos, an hour apart, and copies of each, saved again
    /// at 1600 × 1200: one of the first, three of the second, two of the
    /// third, three of the fourth and one of the fifth, the last of each as
    /// many weeks after its Photo as its number, and those before it a day
    /// apart before that. A Scan groups each Photo and its copies into one
    /// Photo Group, each of another day, that of its last copy, newest first:
    /// of the fifth Photo, two Photos; of the fourth, four; of the third,
    /// three; of the second, four; and of the first, two. So that the order
    /// Most Photos lists them otherwise than newest first: those of the
    /// fourth and the second Photo first, of four each, the newer first, then
    /// that of the third, then those of the fifth and the first, of two each,
    /// the newer first. In the app, a Scan of them takes about four seconds.
    public static let photoGroupsOfManySizes: Fixture = {
      let idPrefix = "photo-groups-of-many-sizes"
      let photos = GeneratedPhoto.distinct(5, idPrefix: idPrefix)
      let copies = zip(photos, [1, 3, 2, 3, 1]).enumerated().flatMap { index, photoAndCopies in
        let (photo, count) = photoAndCopies
        let number = index + 1
        let last = photo.photo.creationDate + Double(number) * 7 * 86_400
        return (1...count).map { copy in
          photo.copy(
            id: "\(idPrefix)-copy-\(number)-\(copy)", savedAt: last - Double(count - copy) * 86_400,
            pixelSize: PixelSize(width: 1600, height: 1200))
        }
      }
      return Fixture(name: idPrefix, photos: photos + copies, pace: .seconds(1))
    }()

    /// The photo-groups-of-many-sizes Fixture's Photos, until the app first
    /// leaves the foreground; from then on, those less the first copy of the
    /// second Photo, as where the User deletes it in Photos while the app is
    /// away. On the app's return, the Photo Group of the second Photo holds
    /// three Photos, and stays of the day of its last copy: so that under Most
    /// Photos, it follows that of the third Photo, of three Photos too and
    /// newer.
    public static let photoGroupsOfManySizesChangingWhileAway = Fixture(
      name: "photo-groups-of-many-sizes-changing-while-away", photos: photoGroupsOfManySizes.photos,
      pace: photoGroupsOfManySizes.pace,
      photosWhileAway: photoGroupsOfManySizes.photos.filter {
        $0.photo.id != "photo-groups-of-many-sizes-copy-2-1"
      })

    /// A thousand different Photos, an hour apart, and a copy of each, saved
    /// again at 1600 × 1200 a week and half an hour after it, so that no copy
    /// is taken within the time window of another Photo. A Scan groups each
    /// Photo and its copy into one Photo Group, a thousand, whose number the
    /// screens write with its digits grouped, as the locale does. With no
    /// pace, a Scan analyzes them as fast as the Stand-ins can.
    public static let thousandCopies: Fixture = {
      let (photos, copies) = distinctWithACopyOfEach(1_000, idPrefix: "thousand-copies") { _ in
        7 * 86_400 + 1_800
      }
      return Fixture(name: "thousand-copies", photos: photos + copies, pace: .zero)
    }()

    /// The sizes in bytes of the four Photos a Deletion deletes of the
    /// reviewed Fixture, where the library knows them.
    private static let sizesToDelete = [
      "favorites-and-edited-2": 2_400_000, "favorites-and-edited-edited": 3_100_000,
      "favorites-and-edited-shot-1": 2_800_000, "favorites-and-edited-shot-2": 2_700_000,
    ]

    public static let all = [
      small, large, thousands, empty, failingAndICloud, limited, copiesFarApart,
      copiesFarApartWithAnotherCopy, copiesFarApartGainingACopyWhileAway,
      copiesFarApartWithAFavorite, copiesFarApartOffline, series, seriesChangingWhileAway,
      seriesWithAChain, screenshots, favoritesAndEdited, reviewed, reviewedChangingBeforeDeleting,
      reviewedAllChangingBeforeDeleting, reviewedOnceDeleted, reviewedWithANewPhoto,
      reviewedWithSizes, reviewedWithSomeSizes, manyReviewed, seriesLessTheCopy, manyPhotoGroups,
      thousandCopies, photoGroupsOfManySizes, photoGroupsOfManySizesChangingWhileAway,
    ]

    public static func named(_ name: String) -> Fixture? {
      all.first { $0.name == name }
    }
  }
#endif
