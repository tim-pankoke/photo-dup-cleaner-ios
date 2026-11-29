import Foundation

/// What the app runs on, chosen by its launch arguments. Debug builds know
/// four, which UI tests pass; release builds ignore them all:
///
/// - `--stand-ins <fixture>` runs the app on the Stand-ins of ADR 0003: the
///   in-memory library of the Fixture named, at the Fixture's pace and with
///   the Fixture's Access, and the Stand-in analyzer. Where the app asks for
///   Access, the User answers in the Stand-ins' alert.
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
/// - `--empty-store` erases the store before the app opens it.
///
/// Without them, the app runs on an empty library with full Access. The store
/// lies in `storeDirectory`, which is its own and kept out of backups
/// (`SwiftDataStore`): the app's is `PhotoDupCleaner` in Application Support.
@MainActor
public struct Launch {
  /// The model the app's screens bind to.
  public let model: LibraryModel
  #if DEBUG
    /// The Stand-ins' library, where `--stand-ins` chose it, and otherwise
    /// nil. The app presents the Stand-ins' alert, picker and page of the app
    /// in Settings over it, in place of iOS's, which show the real library
    /// alone.
    public let standIns: InMemoryPhotoLibrary?
  #endif

  public init(
    arguments: [String],
    storeDirectory: URL = .applicationSupportDirectory.appending(
      path: "PhotoDupCleaner", directoryHint: .isDirectory)
  ) throws {
    let options = try LaunchOptions(arguments)
    let store = try SwiftDataStore(directory: storeDirectory, erasing: options.emptiesStore)
    #if DEBUG
      if let fixture = options.fixture {
        let standIns = InMemoryPhotoLibrary(
          fixture.photos, pace: fixture.pace, access: options.access ?? fixture.access,
          whenAsked: nil, holdingAfter: options.holdsAfter)
        self.standIns = standIns
        model = LibraryModel(library: standIns, analyzer: StandInAnalyzer(), store: store)
        return
      }
      standIns = nil
    #endif
    model = LibraryModel(
      library: EmptyPhotoLibrary(), analyzer: EmptyLibraryAnalyzer(), store: store)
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

    /// The Access that `--access` names, by its name.
    private static let accesses: [String: LibraryAccess] = [
      "not-yet-asked": .notYetAsked, "full": .full, "limited": .limited, "denied": .denied,
      "restricted": .restricted,
    ]
  #endif

  init(_ arguments: [String]) throws {
    #if DEBUG
      emptiesStore = arguments.contains("--empty-store")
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
