import Foundation

/// What the app runs on, chosen by its launch arguments. Without one, it runs
/// on the real library, which the app hands over (the PhotoKit adapter),
/// analyzes it with the Vision analyzer, submits each Scan the User starts
/// with a tap to iOS's scheduler of continued tasks, which the app hands over
/// too (its adapter of the BackgroundTasks framework), and keeps all that
/// outlives the app (`LibraryModelStore`) in its store in `storeDirectory`,
/// which is its own and kept out of backups (`SwiftDataStore`): the app's is
/// `PhotoDupCleaner` in Application Support.
///
/// Debug builds know twelve launch arguments, which UI tests pass; release
/// builds ignore them all:
///
/// - `--stand-ins <fixture>` runs the app on the Stand-ins of ADR 0003: the
///   in-memory library of the Fixture named, at the Fixture's pace, taking
///   `Fixture.originalPace` for each Original, with the Fixture's Access,
///   changing to the Fixture's Photos for while the app is away the first
///   time it leaves the foreground, and to those for right before deleting
///   the first time the app reads Photos by their identifiers, where it has
///   some; the Stand-in analyzer; and the Stand-in for iOS's scheduler of
///   continued tasks, which refuses each task, as the simulator does, so that
///   a Scan pauses as the app leaves the foreground. Where the app asks for
///   Access, the User answers in the Stand-ins' alert, and where it asks to
///   delete Photos, in the Stand-ins' question, which deletes them once
///   allowed. With `--empty-store`, the store holds the Fixture's Decisions,
///   where it has some, so that its first Scan shows the Photo Groups the
///   User reviewed.
/// - `--continued-task <answer>`, beside `--stand-ins`, has their scheduler
///   answer each submission so: `runs`, where it runs the task, so that a
///   Scan the User started with a tap goes on as the app leaves the
///   foreground, for as long as the app keeps running there; or `refuses`,
///   as without the argument. Without `--stand-ins`, it changes nothing.
/// - `--deletion <deletion>`, beside `--stand-ins`, has the in-memory library
///   answer a request to delete Photos otherwise: `fails` once the User
///   allowed it in the Stand-ins' question, with a reason, deleting nothing,
///   as iOS may; or `never-asks`, where the question never shows and the
///   request waits until the app ends, as iOS never asks about some Photos
///   (spec 0002, Further Notes).
/// - `--access <access>`, beside `--stand-ins`, starts the in-memory library
///   with another Access: `not-yet-asked`, `full`, `limited`, `denied` or
///   `restricted`.
/// - `--hold-after <n>` holds the Scan of the Stand-ins once it is done with
///   n Photos, a whole number from 0 on: the in-memory library hands out the
///   thumbnails of the first n Photos, in creation order, at the Fixture's
///   pace, and holds back the request of every later Photo until its task is
///   cancelled, or until the app leaves the foreground once it has held one
///   back, when it hands them out at the pace, so that a Scan that goes on in
///   its continued task runs. So the Scan stays running at "n of m", however
///   slow the device, until the User cancels it or the app leaves the
///   foreground, and the Scans after that stop, and one that goes on in the
///   background, run at the pace. A Check that comes to a later Photo before
///   any request was cancelled is held so too, until the app leaves the
///   foreground. Without `--stand-ins`, it holds nothing.
/// - `--reading-pace <seconds>` has the in-memory library take that many
///   seconds, a whole number from 0 on, each time it hands out its Photos,
///   so that the library check at launch and on each return to the
///   foreground can be watched while it reads them. Without `--stand-ins`,
///   it changes nothing.
/// - `--original-pace <seconds>` has the in-memory library take that many
///   seconds, a whole number from 0 on, for each Original, in place of the
///   Fixtures' five (`Fixture.originalPace`): with 0, it hands each out at
///   once, as the iPhone does in a fraction of a second, so that one comes
///   while a swipe in the full-screen view still moves. Without
///   `--stand-ins`, it changes nothing.
/// - `--stand-in-analyzer` analyzes the real library with the Stand-in
///   analyzer, since Vision gives no usable results in the simulator, as the
///   smoke test runs on the simulator's own library, and in the Readout the
///   test that the app changes nothing in it, and those that delete Photos
///   of the Seed from it. It keeps the Analyses in a store in memory, which
///   starts empty at every launch, so that they never meet the Vision
///   analyzer's in its store: a launch without the argument would take them
///   as up to date. All else the app keeps of that launch
///   (`LibraryModelStore`) stays in that store too, and so is gone at the
///   next launch. So the store on disk stays as it is, `--empty-store` and
///   `--store-of-spec-0001` beside it too. Beside `--stand-ins`, whose
///   analyzer it is already, it changes nothing.
/// - `--empty-store` erases the store before the app opens it, all it keeps
///   (`LibraryModelStore`); beside `--stand-ins`, it then holds the
///   Fixture's Decisions.
/// - `--store-of-spec-0001` erases of the store what a store of spec 0001
///   did not keep, all but its Analyses, its Decisions and its settings, so
///   that the app launches as it does the first time after the update.
/// - `--readout` shows the Readout in place of the app's tabs: it adds the
///   Seed to the real library and lists what the PhotoKit adapter hands out
///   (`App/PhotoDupCleaner/ReadoutView.swift`). The model is built as
///   without it, and the tabs that the Readout opens bind to it. Only debug
///   builds for the simulator hold the Readout, since it changes the
///   library; a debug build for the iPhone shows the tabs.
/// - `--reduce-motion` has the app's screens move as under iOS's Reduce
///   Motion, which a UI test cannot turn on: the app hands it to its views
///   as SwiftUI's Reduce Motion (`reducesMotion`), whatever the device's
///   setting is. Without it, they follow the device's.
@MainActor
public struct Launch {
  /// The model the app's screens bind to.
  public let model: LibraryModel
  #if DEBUG
    /// Whether `--readout` asks for the Readout.
    public let showsTheReadout: Bool
    /// Whether `--reduce-motion` has the app's screens move as under iOS's
    /// Reduce Motion, whatever the device's setting is.
    public let reducesMotion: Bool
    /// The Stand-ins' library, where `--stand-ins` chose it, and otherwise
    /// nil. The app presents the Stand-ins' alert, picker and page of the app
    /// in Settings over it, in place of iOS's, which show the real library
    /// alone.
    public let standIns: InMemoryPhotoLibrary?
  #endif

  /// The launch with the arguments iOS hands the app, on `library`, the real
  /// one, and submitting to `continuedTaskScheduler`, iOS's, unless the
  /// arguments choose the Stand-ins in their place.
  public init(
    arguments: [String], library: any PhotoLibrary,
    continuedTaskScheduler: any ContinuedTaskScheduler,
    storeDirectory: URL = .applicationSupportDirectory.appending(
      path: "PhotoDupCleaner", directoryHint: .isDirectory)
  ) throws {
    let options = try LaunchOptions(arguments)
    /// The app's store, which `--empty-store` erases first.
    func storeOnDisk() throws -> SwiftDataStore {
      try SwiftDataStore(
        directory: storeDirectory, erasing: options.emptiesStore,
        erasingWhatSpec0001DidNotKeep: options.erasesWhatSpec0001DidNotKeep)
    }
    #if DEBUG
      showsTheReadout = options.showsTheReadout
      reducesMotion = options.reducesMotion
      if let fixture = options.fixture {
        let standIns = InMemoryPhotoLibrary(
          fixture: fixture, readingPace: options.readingPace, pace: fixture.pace,
          originalPace: options.originalPace, access: options.access, whenAsked: nil,
          holdingAfter: options.holdsAfter, deleting: options.deleting)
        self.standIns = standIns
        // The store `--empty-store` erased holds the Fixture's Decisions.
        let store =
          options.emptiesStore
          ? try SwiftDataStore(directory: storeDirectory, erasing: true, holding: fixture.decisions)
          : try storeOnDisk()
        model = LibraryModel(
          library: standIns, analyzer: StandInAnalyzer(), store: store,
          continuedTaskScheduler: StandInContinuedTaskScheduler(
            answer: options.continuedTaskAnswer ?? .refuses))
        return
      }
      standIns = nil
      if options.analyzesWithTheStandIn {
        model = LibraryModel(
          library: library, analyzer: StandInAnalyzer(), store: try SwiftDataStore(),
          continuedTaskScheduler: continuedTaskScheduler)
        return
      }
    #endif
    model = LibraryModel(
      library: library, analyzer: VisionAnalyzer(), store: try storeOnDisk(),
      continuedTaskScheduler: continuedTaskScheduler)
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
    /// `--reading-pace` is the last argument.
    case missingReadingPace
    /// `--reading-pace` gives no whole number of seconds from 0 on.
    case invalidReadingPace(String)
    /// `--original-pace` is the last argument.
    case missingOriginalPace
    /// `--original-pace` gives no whole number of seconds from 0 on.
    case invalidOriginalPace(String)
    /// `--continued-task` is the last argument.
    case missingContinuedTaskAnswer
    /// `--continued-task` names no answer there is.
    case unknownContinuedTaskAnswer(String)
    /// `--deletion` is the last argument.
    case missingDeletion
    /// `--deletion` names no way of the Stand-ins to answer a Deletion.
    case unknownDeletion(String)
    /// `--deletion` comes without `--stand-ins`, whose library it would
    /// answer.
    case deletionWithoutStandIns
  }
#endif

/// What the launch arguments ask for. In a release build, nothing.
private struct LaunchOptions {
  var emptiesStore = false
  var erasesWhatSpec0001DidNotKeep = false
  #if DEBUG
    var fixture: Fixture?
    var access: LibraryAccess?
    /// How many Photos the Scan of the Stand-ins is done with before they
    /// hold it; nil where they hold none.
    var holdsAfter: Int?
    /// How long the Stand-ins take each time they hand out their Photos.
    var readingPace = Duration.zero
    /// How long the Stand-ins take for each Original.
    var originalPace = Fixture.originalPace
    /// Whether the real library is analyzed with the Stand-in analyzer.
    var analyzesWithTheStandIn = false
    var showsTheReadout = false
    var reducesMotion = false
    /// How the Stand-ins' scheduler answers each submission of a continued
    /// task; nil where no argument says.
    var continuedTaskAnswer: StandInContinuedTaskScheduler.Answer?
    /// How the Stand-ins answer a request to delete Photos: in their
    /// question, unless `--deletion` names another way.
    var deleting = InMemoryPhotoLibrary.Deleting.asks

    /// The ways of the Stand-ins to answer a Deletion that `--deletion`
    /// names, by their names.
    private static let deletions: [String: InMemoryPhotoLibrary.Deleting] = [
      "fails": .failsOnceAllowed(
        reason: "The operation couldn’t be completed. (Stand-ins: the library is busy.)"),
      "never-asks": .neverAsks,
    ]

    /// The Access that `--access` names, by its name.
    private static let accesses: [String: LibraryAccess] = [
      "not-yet-asked": .notYetAsked, "full": .full, "limited": .limited, "denied": .denied,
      "restricted": .restricted,
    ]
    /// The answers that `--continued-task` names, by their names.
    private static let continuedTaskAnswers: [String: StandInContinuedTaskScheduler.Answer] = [
      "runs": .runs, "refuses": .refuses,
    ]
  #endif

  init(_ arguments: [String]) throws {
    #if DEBUG
      emptiesStore = arguments.contains("--empty-store")
      erasesWhatSpec0001DidNotKeep = arguments.contains("--store-of-spec-0001")
      analyzesWithTheStandIn = arguments.contains("--stand-in-analyzer")
      showsTheReadout = arguments.contains("--readout")
      reducesMotion = arguments.contains("--reduce-motion")
      holdsAfter = try Self.wholeNumber(
        after: "--hold-after", in: arguments, missing: .missingHoldCount,
        invalid: LaunchArgumentError.invalidHoldCount)
      if let seconds = try Self.wholeNumber(
        after: "--reading-pace", in: arguments, missing: .missingReadingPace,
        invalid: LaunchArgumentError.invalidReadingPace)
      {
        readingPace = .seconds(seconds)
      }
      if let seconds = try Self.wholeNumber(
        after: "--original-pace", in: arguments, missing: .missingOriginalPace,
        invalid: LaunchArgumentError.invalidOriginalPace)
      {
        originalPace = .seconds(seconds)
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
      if let name = try Self.value(
        of: "--continued-task", in: arguments, missing: .missingContinuedTaskAnswer)
      {
        guard let answer = Self.continuedTaskAnswers[name] else {
          throw LaunchArgumentError.unknownContinuedTaskAnswer(name)
        }
        continuedTaskAnswer = answer
      }
      if let name = try Self.value(of: "--deletion", in: arguments, missing: .missingDeletion) {
        guard let deleting = Self.deletions[name] else {
          throw LaunchArgumentError.unknownDeletion(name)
        }
        guard fixture != nil else { throw LaunchArgumentError.deletionWithoutStandIns }
        self.deleting = deleting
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

    /// The whole number from 0 on that follows the flag given, or nil
    /// without the flag. It throws the error given where the flag is the
    /// last argument, and the one `invalid` makes of the argument that
    /// follows it where that is no whole number from 0 on.
    private static func wholeNumber(
      after flag: String, in arguments: [String], missing: LaunchArgumentError,
      invalid: (String) -> LaunchArgumentError
    ) throws -> Int? {
      guard let value = try value(of: flag, in: arguments, missing: missing) else { return nil }
      guard let number = Int(value), number >= 0 else { throw invalid(value) }
      return number
    }
  #endif
}
