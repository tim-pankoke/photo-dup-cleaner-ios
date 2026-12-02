import Foundation

/// What the app runs on, chosen by its launch arguments. Without one, it runs
/// on the real library, which the app hands over (the PhotoKit adapter),
/// analyzes it with the Vision analyzer, and keeps the Analyses, the User's
/// Decisions and the settings in its store in `storeDirectory`, which is its
/// own and kept out of backups (`SwiftDataStore`): the app's is
/// `PhotoDupCleaner` in Application Support.
///
/// Debug builds know six launch arguments, which UI tests pass; release
/// builds ignore them all:
///
/// - `--stand-ins <fixture>` runs the app on the Stand-ins of ADR 0003: the
///   in-memory library of the Fixture named, at the Fixture's pace, taking
///   `Fixture.originalPace` for each Original, and with the Fixture's Access,
///   and the Stand-in analyzer. Where the app asks for Access, the User
///   answers in the Stand-ins' alert.
/// - `--access <access>`, beside `--stand-ins`, starts the in-memory library
///   with another Access: `not-yet-asked`, `full`, `limited`, `denied` or
///   `restricted`.
/// - `--hold-after <n>` holds the Scan of the Stand-ins once it is done with
///   n Photos, a whole number from 0 on: the in-memory library hands out the
///   thumbnails of the first n Photos, in creation order, at the Fixture's
///   pace, and holds back the request of every later Photo until its task is
///   cancelled. So the Scan stays running at "n of m", however slow the
///   device, until the User cancels it or the app leaves the foreground, and
///   the Scans after that stop run at the pace. Without `--stand-ins`, it
///   holds nothing.
/// - `--stand-in-analyzer` analyzes the real library with the Stand-in
///   analyzer, since Vision gives no usable results in the simulator, as the
///   smoke test runs on the simulator's own library, and the test that the
///   app changes nothing in it, in the Readout. It keeps the Analyses
///   in a store in memory, which starts empty at every launch, so that they
///   never meet the Vision analyzer's in its store: a launch without the
///   argument would take them as up to date. The User's Decisions and the
///   settings changed on that launch stay in that store too, and so are gone
///   at the next launch.
///   So the store on disk stays as it is, `--empty-store` beside it too.
///   Beside `--stand-ins`, whose analyzer it is already, it changes nothing.
/// - `--empty-store` erases the store before the app opens it, its Analyses,
///   its Decisions and its settings.
/// - `--readout` shows the Readout in place of the Photo Groups screen: it
///   adds the Seed to the real library and lists what the PhotoKit adapter
///   hands out (`App/PhotoDupCleaner/ReadoutView.swift`). The model is built
///   as without it, and the Photo Groups screen that the Readout opens binds
///   to it. Only debug builds for the simulator hold the Readout, since it
///   changes the library; a debug build for the iPhone shows the Photo Groups
///   screen.
@MainActor
public struct Launch {
  /// The model the app's screens bind to.
  public let model: LibraryModel
  #if DEBUG
    /// Whether `--readout` asks for the Readout.
    public let showsTheReadout: Bool
    /// The Stand-ins' library, where `--stand-ins` chose it, and otherwise
    /// nil. The app presents the Stand-ins' alert, picker and page of the app
    /// in Settings over it, in place of iOS's, which show the real library
    /// alone.
    public let standIns: InMemoryPhotoLibrary?
  #endif

  /// The launch with the arguments iOS hands the app, on `library`, the real
  /// one, unless the arguments choose the Stand-ins in its place.
  public init(
    arguments: [String], library: any PhotoLibrary,
    storeDirectory: URL = .applicationSupportDirectory.appending(
      path: "PhotoDupCleaner", directoryHint: .isDirectory)
  ) throws {
    let options = try LaunchOptions(arguments)
    /// The app's store, which `--empty-store` erases first.
    func storeOnDisk() throws -> SwiftDataStore {
      try SwiftDataStore(directory: storeDirectory, erasing: options.emptiesStore)
    }
    #if DEBUG
      showsTheReadout = options.showsTheReadout
      if let fixture = options.fixture {
        let standIns = InMemoryPhotoLibrary(
          fixture.photos, pace: fixture.pace, originalPace: Fixture.originalPace,
          access: options.access ?? fixture.access, whenAsked: nil,
          holdingAfter: options.holdsAfter)
        self.standIns = standIns
        model = LibraryModel(
          library: standIns, analyzer: StandInAnalyzer(), store: try storeOnDisk())
        return
      }
      standIns = nil
      if options.analyzesWithTheStandIn {
        model = LibraryModel(
          library: library, analyzer: StandInAnalyzer(), store: try SwiftDataStore())
        return
      }
    #endif
    model = LibraryModel(library: library, analyzer: VisionAnalyzer(), store: try storeOnDisk())
  }
}

#if DEBUG
  public enum LaunchArgumentError: Error, Equatable {
    /// `--stand-ins` is the last argument.
    case missingFixture
    /// `--stand-ins` names no Fixture there is.
    case unknownFixture(String)
    /// `--access` is the last argument.
    case missingAccess
    /// `--access` names no Access there is.
    case unknownAccess(String)
    /// `--access` comes without `--stand-ins`, whose library it would start.
    case accessWithoutStandIns
    /// `--hold-after` is the last argument.
    case missingHoldCount
    /// `--hold-after` gives no whole number from 0 on.
    case invalidHoldCount(String)
  }
#endif

/// What the launch arguments ask for. In a release build, nothing.
private struct LaunchOptions {
  var emptiesStore = false
  #if DEBUG
    var fixture: Fixture?
    var access: LibraryAccess?
    /// How many Photos the Scan of the Stand-ins is done with before they
    /// hold it; nil where they hold none.
    var holdsAfter: Int?
    /// Whether the real library is analyzed with the Stand-in analyzer.
    var analyzesWithTheStandIn = false
    var showsTheReadout = false

    /// The Access that `--access` names, by its name.
    private static let accesses: [String: LibraryAccess] = [
      "not-yet-asked": .notYetAsked, "full": .full, "limited": .limited, "denied": .denied,
      "restricted": .restricted,
    ]
  #endif

  init(_ arguments: [String]) throws {
    #if DEBUG
      emptiesStore = arguments.contains("--empty-store")
      analyzesWithTheStandIn = arguments.contains("--stand-in-analyzer")
      showsTheReadout = arguments.contains("--readout")
      if let count = try Self.value(of: "--hold-after", in: arguments, missing: .missingHoldCount) {
        guard let held = Int(count), held >= 0 else {
          throw LaunchArgumentError.invalidHoldCount(count)
        }
        holdsAfter = held
      }
      if let name = try Self.value(of: "--stand-ins", in: arguments, missing: .missingFixture) {
        guard let fixture = Fixture.named(name) else {
          throw LaunchArgumentError.unknownFixture(name)
        }
        self.fixture = fixture
      }
      if let name = try Self.value(of: "--access", in: arguments, missing: .missingAccess) {
        guard let access = Self.accesses[name] else {
          throw LaunchArgumentError.unknownAccess(name)
        }
        guard fixture != nil else { throw LaunchArgumentError.accessWithoutStandIns }
        self.access = access
      }
    #endif
  }

  #if DEBUG
    /// The argument that follows the flag given, or nil without the flag. It
    /// throws the error given where the flag is the last argument.
    private static func value(
      of flag: String, in arguments: [String], missing: LaunchArgumentError
    ) throws -> String? {
      guard let index = arguments.firstIndex(of: flag) else { return nil }
      guard index + 1 < arguments.endIndex else { throw missing }
      return arguments[index + 1]
    }
  #endif
}
