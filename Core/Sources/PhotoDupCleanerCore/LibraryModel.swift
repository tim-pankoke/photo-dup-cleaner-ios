import CoreGraphics
import Foundation
import Observation

/// The one model the screens bind to. It is built from a photo library, an
/// analyzer and a store, so that tests and the Stand-ins can replace each.
@MainActor @Observable
public final class LibraryModel {
  /// The state of the Scan, which a Check leaves as it is: a Check shows only
  /// as the library check checking.
  public enum ScanState: Sendable, Hashable {
    /// No Scan has run since the app started.
    case idle
    case running
    /// The app left the foreground during the Scan, which had no continued
    /// task that iOS ran, or iOS ended the task while the app was away; the
    /// Scan stopped after saving what it analyzed. The app's return resumes
    /// it, without a continued task. The state lives
    /// in memory only: a launch after iOS terminated the app starts idle,
    /// with the last Scan's outcome unfinished, and resumes the Scan, which
    /// continues where this one stopped (`open()`).
    case paused
    /// The User cancelled the Scan, which stopped after saving what it
    /// analyzed. The next Scan continues where it stopped.
    case cancelled
    case complete
  }

  /// The state of the library check (spec 0002, The Library Model), which
  /// `open()` runs each time the app opens.
  public enum LibraryCheck: Sendable, Hashable {
    /// The Photo Groups shown may hold Photos that are gone from the
    /// library: from the model's start, and each time the app opens, until
    /// the model has read the library and dropped them; and, where the last
    /// Scan was complete, may lack Photos new to the library or edited,
    /// until the Check has analyzed them and grouped the Photos again. The
    /// screen says "Checking for changes…". A pause leaves it checking, until
    /// the app opens again.
    case checking
    /// The Photo Groups shown hold only Photos the library held when the
    /// model, or a Scan, read it last; and, after a Check, every Photo it
    /// could analyze.
    case upToDate
  }

  /// What the User lets the app read of the library.
  public private(set) var access: LibraryAccess

  /// Whether the Photo Groups shown are compared with the library as it is
  /// since the app last opened.
  public private(set) var libraryCheck = LibraryCheck.checking
  /// How the last Scan ended, as the store keeps it: none yet until the
  /// model has read it at launch (`open()`), or a Scan starts. A running
  /// Scan counts as unfinished until it ends otherwise.
  public private(set) var lastScanOutcome = ScanOutcome.noneYet
  /// The saving of the last Scan's outcome, each after the one before, so
  /// that the store keeps the last.
  private var savingOutcome: Task<Void, Never>?
  /// The reading of what the store keeps for the launch, which the first
  /// `open()` starts.
  private var readingTheStore: Task<Void, Never>?
  /// The library check under way, or the last one, which runs the Check
  /// where the last Scan was complete.
  private var checking: Task<Void, Never>?
  /// Whether the library check under way runs a Check.
  private var isRunningACheck = false

  /// Whether the first Scan waits for the User's answer to its request for
  /// full Access, while iOS's alert, or the Stand-ins', asks them.
  public private(set) var isAskingForAccess = false

  public private(set) var scanState = ScanState.idle {
    // Only a running Scan goes on in its continued task.
    didSet { if scanState != .running { continuedTask = nil } }
  }
  /// The Photos the library handed out when a Scan, or a Check, last read it:
  /// the running one, or, until that has read the library, the last one.
  /// None until either has read the library. Their favorite, edited and
  /// screenshot status and their pixel size are the library's at that read,
  /// since an Analysis holds none of them.
  public private(set) var photos: [Photo] = []
  /// How many `photos` there are.
  public var photosInLibrary: Int {
    photos.count
  }
  /// The Photos of those that have an Analysis of the Photo as it is: those
  /// the store held one of when that Scan read it, and those analyzed since.
  /// A Photo edited since its Analysis, or whose Analysis carries another
  /// version, counts once it is analyzed again.
  public private(set) var photosAnalyzed = 0
  /// The Photos of those that Scan could not analyze, and that so have no
  /// Analysis: their thumbnail did not come, even with network access, or the
  /// analyzer could not analyze it. The next Scan tries them again, and counts
  /// afresh.
  public private(set) var photosNotAnalyzed = 0
  /// How many of `photos` that Scan is done with: those analyzed, and those
  /// it could not analyze. A running Scan's progress is their share.
  public var photosDone: Int {
    photosAnalyzed + photosNotAnalyzed
  }
  /// How far the running Scan has come, from 0 to 1: the share of the
  /// library's Photos that it is done with, `photosDone`, so that a Scan that
  /// continues where the last one stopped starts where that one was. Nil
  /// while no Scan runs, as while a Check runs, which shows no progress, and
  /// while the running one has not yet read the library and so cannot know
  /// how many Photos there are. Each change shows in the Scan's continued
  /// task, where iOS runs one, as `photosDone` of `photosInLibrary`.
  public private(set) var progress: Double? {
    didSet { showTheProgress() }
  }

  /// The Photo Groups of the library's Photos, newest first by their newest
  /// Photo, grouped from their Analyses, each with its Suggestion, ranked
  /// from its Photos in creation order and their Analyses, and with the
  /// User's Decision that applies to it, or whether it changed since one, of
  /// the Decisions the store keeps and those made since: once the last Scan
  /// was complete, or stopped; or, until a Scan starts, at launch, first
  /// those the store keeps, as the model last published them, and then,
  /// once it has read the library, those grouped from the stored Analyses
  /// (`open()`). None before either. On each return to the foreground, they
  /// are grouped again from the Distances kept, less every Photo that is
  /// gone or was edited since (`open()`). From when a Scan, or a Check, has
  /// read the library until it is complete or has stopped, they are grouped
  /// again from the Distances kept when they were grouped last, among the
  /// Photos it read: less every Photo that is gone or was edited since; or,
  /// where the model has grouped none since launch, as where it resumes a
  /// Scan or runs a Check as the app launches, from the stored Analyses that
  /// describe those Photos as they are. A Scan, or a Check, groups the
  /// Photos it has Analyses of once it is complete, and so does one that
  /// stops before, those it found up to date and those it analyzed, so that
  /// they show what it analyzed (`isPartial`); where it analyzed none, they
  /// stay as it grouped them once it had read the library. A changed setting
  /// groups the Photos grouped last again from the Distances kept, without a
  /// Scan (`settings`).
  ///
  /// They are `grouped` with the Decisions applied, and only
  /// `applyTheDecisions()` sets them: after each grouping, and after each
  /// change of the Decisions. The store keeps each grouping, without the
  /// Decisions, for the next launch (`waitUntilTheStoreKeepsWhatItShows()`).
  public private(set) var photoGroups: [PhotoGroup] = []

  /// The Photo Groups the User has yet to review, which the list shows first:
  /// of `photoGroups`, those not reviewed, in their order, newest first.
  public var photoGroupsToReview: [PhotoGroup] {
    photoGroups.filter { !$0.isReviewed }
  }

  /// The Photo Groups the User reviewed, with Done or Keep All, which the
  /// list shows in its Reviewed section at its end: of `photoGroups`, those
  /// reviewed, in their order, newest first.
  public var reviewedPhotoGroups: [PhotoGroup] {
    photoGroups.filter(\.isReviewed)
  }

  /// Whether the screen says "All groups reviewed": where it shows Photo
  /// Groups, and every one of them is reviewed. Where it shows none, it says
  /// "No similar photos found" instead, or what it says before the first
  /// Scan.
  public var showsAllPhotoGroupsReviewed: Bool {
    !photoGroups.isEmpty && photoGroupsToReview.isEmpty
  }

  /// The Photo Group to review that the screen opens after Done or Keep All
  /// on the Photo Group identified: of `photoGroups`, the first after it that
  /// is to review, or else, past the last, the first before it; nil where no
  /// other is to review, and the screen returns to the list. Where the model
  /// has no Photo Group of exactly those Photos, as where a Scan changed it
  /// meanwhile, the first that is to review.
  public func nextPhotoGroupToReview(after photoGroupID: PhotoGroup.ID) -> PhotoGroup? {
    let position = photoGroups.firstIndex { $0.id == photoGroupID }
    let after = position.map { photoGroups[($0 + 1)...] + photoGroups[..<$0] } ?? photoGroups[...]
    return after.first { !$0.isReviewed }
  }

  /// The Photos a deletion deletes now (spec 0002, Deletion), which the
  /// Delete button counts: of each reviewed Photo Group, every Photo that is
  /// not one of its Keepers, and never a favorite; none of a Photo Group that
  /// would keep none of its Photos, since each keeps at least one; and none
  /// of a Photo Group to review. In the order of `photoGroups`, and of the
  /// Photos of each, newest first. None where no Photo Group is reviewed.
  public var photosToDelete: [Photo] {
    reviewedPhotoGroups.flatMap(\.photosToDelete)
  }

  /// How many Photos of the reviewed Photo Groups stay where a deletion
  /// deletes `photosToDelete`, as its summary says: their Keepers, and every
  /// Photo of one kept whole, or of one that would keep none.
  public var photosStaying: Int {
    reviewedPhotoGroups.reduce(0) { $0 + $1.photos.count } - photosToDelete.count
  }

  /// The Reclaimable Space of a deletion of `photosToDelete`, as the
  /// summary says, from their sizes, which it reads from the library
  /// (`PhotoLibrary.sizes(of:)`): about their sum, where the library knows
  /// every one; at least the sum of those it knows, where it does not know
  /// some; and nil where it knows none, as before iOS 27, and where there
  /// are no Photos to delete (spec 0002, Deletion).
  public func reclaimableSpace() async -> ReclaimableSpace? {
    let photoIDs = Set(photosToDelete.map(\.id))
    let sizes = await library.sizes(of: photoIDs).filter { photoIDs.contains($0.key) }
    guard !sizes.isEmpty else { return nil }
    let bytes = sizes.values.reduce(0, +)
    return sizes.count == photoIDs.count ? .about(bytes: bytes) : .atLeast(bytes: bytes)
  }

  /// Whether `delete()` starts a deletion, and so whether the Delete button
  /// and the summary's confirm button can be tapped: where there are Photos
  /// to delete, once the library check is up to date, while no Scan runs,
  /// and no deletion is under way. While the app checks for changes, or a
  /// Scan runs, the Delete button waits (spec 0002, user story 52).
  public var canDelete: Bool {
    !photosToDelete.isEmpty && libraryCheck == .upToDate && scanState != .running
      && deletionStep == nil
  }

  /// What a deletion under way does, as the screen says.
  public enum DeletionStep: Sendable, Hashable {
    /// It reads the library's Photos: right before it asks iOS, and again
    /// once iOS deleted the Photos, or failed.
    case readingTheLibrary
    /// It waits for iOS's answer to its request to delete that many Photos,
    /// since the time given, while iOS asks the User.
    case waitingForIOS(photos: Int, since: Date)
  }

  /// The step of the deletion under way; nil while none is.
  public private(set) var deletionStep: DeletionStep?

  /// How long the model waits for iOS's answer before the screen adds that
  /// the app may have to be launched again if no question appears: 10
  /// seconds (spec 0002, Deletion).
  public static let secondsToWaitForIOSBeforeSuggestingALaunch: TimeInterval = 10

  /// Whether the screen adds, at the time given, that the app may have to be
  /// launched again if no question appears: once the model has waited for
  /// iOS's answer `secondsToWaitForIOSBeforeSuggestingALaunch` or longer.
  /// iOS never asks about some Photos, and later requests wait until the app
  /// is launched again (spec 0002, Further Notes); the app cannot end the
  /// request itself.
  public func suggestsALaunch(at now: Date) -> Bool {
    guard case .waitingForIOS(_, let since) = deletionStep else { return false }
    return now.timeIntervalSince(since) >= Self.secondsToWaitForIOSBeforeSuggestingALaunch
  }

  /// Deletes `photosToDelete`, as the summary's confirm button does, and
  /// returns what it came to: the one function of the app that deletes
  /// Photos, behind the review and the summary (spec 0002, Further Notes).
  /// Where `canDelete` is false, it does nothing, and returns nil.
  ///
  /// Right before it asks iOS, it reads the library's Photos again, those of
  /// the reviewed Photo Groups it deletes from, and leaves out each of them
  /// one of whose Photos is gone, was modified since the model read it, or
  /// became a favorite while it would be deleted: that Photo Group comes back
  /// for review, with an unreviewed Decision of its Keepers as they are.
  /// Where nothing is left to delete, it asks iOS nothing, and checks the
  /// library, as `open()` does.
  ///
  /// It asks iOS once for all the Photos left, and then:
  ///
  /// - **Deleted**: the Photo Groups it deleted from are gone, with their
  ///   Decisions, and the Analyses of the deleted Photos, also in the store.
  ///   The Keepers left of one, where two or more stay, form a Photo Group
  ///   of their own, which the User kept whole: they get a reviewed
  ///   Decision that keeps them all. Then it checks the library.
  /// - **Declined**: nothing changes, and the reviews are kept.
  /// - **Failed**: it checks the library, and changes nothing else; iOS's
  ///   reason is in the result.
  @discardableResult
  public func delete() async -> DeletionResult? {
    guard canDelete else { return nil }
    let deletingFrom = reviewedPhotoGroups.filter { !$0.photosToDelete.isEmpty }
    deletionStep = .readingTheLibrary
    defer { deletionStep = nil }
    let read = await library.photos(identifiedBy: Set(deletingFrom.flatMap(\.id)))
    let photosNow = Dictionary(read.map { ($0.id, $0) }, uniquingKeysWith: { $1 })
    let changed = deletingFrom.filter { $0.hasChanged(asTheLibraryHolds: photosNow) }
    let unchanged = deletingFrom.filter { !$0.hasChanged(asTheLibraryHolds: photosNow) }
    for photoGroup in changed {
      let sendingItBack = photoGroup.decisionSendingItBackForReview
      decisions.insert(sendingItBack)
      await save(sendingItBack)
    }
    let toDelete = unchanged.flatMap(\.photosToDelete)
    guard !toDelete.isEmpty else {
      await checkTheLibrary()
      return DeletionResult(
        answer: nil, photosDeleted: 0, photoGroupsSentBackForReview: changed.map(\.id))
    }
    deletionStep = .waitingForIOS(photos: toDelete.count, since: .now)
    let answer = await library.delete(Set(toDelete.map(\.id)))
    deletionStep = .readingTheLibrary
    switch answer {
    case .deleted:
      await forget(unchanged, deleted: toDelete)
      await checkTheLibrary()
    case .declined:
      break
    case .failed:
      await checkTheLibrary()
    }
    return DeletionResult(
      answer: answer, photosDeleted: answer == .deleted ? toDelete.count : 0,
      photoGroupsSentBackForReview: changed.map(\.id))
  }

  /// Forgets the Photo Groups given, once iOS deleted the Photos given of
  /// them: they no longer show, and their Decisions and the deleted Photos'
  /// Analyses are deleted. The Keepers left of one, where two or more stay,
  /// get a reviewed Decision that keeps them all, as the Photo Group they
  /// form once grouped again.
  private func forget(_ deletedFrom: [PhotoGroup], deleted: [Photo]) async {
    let deletedIDs = Set(deleted.map(\.id))
    var decisions = decisions
    var keptWhole: [Decision] = []
    for photoGroup in deletedFrom {
      decisions.remove(on: Set(photoGroup.id))
      let left = Set(photoGroup.id).subtracting(deletedIDs)
      if left.count > 1 {
        keptWhole.append(Decision(photoIDs: left, keepers: left, isReviewed: true))
      }
    }
    for decision in keptWhole {
      decisions.insert(decision)
    }
    self.decisions = decisions
    let deletedFromIDs = Set(deletedFrom.map(\.id))
    grouped.removeAll { deletedFromIDs.contains($0.id) }
    await changeTheStoredDecisions { [deletedFrom] store in
      try await store.deleteDecisions(on: deletedFrom.map { Set($0.id) })
    }
    for decision in keptWhole {
      await save(decision)
    }
    await delete(analysesOf: deletedIDs)
  }

  /// The Photo Groups as the model last grouped them, or, at launch, as the
  /// store keeps them, without the User's Decisions: each grouping sets
  /// them, and so publishes `photoGroups`.
  private var grouped: [PhotoGroup] = [] {
    didSet { applyTheDecisions() }
  }

  /// The settings grouping and ranking take (spec 0002, Settings): the
  /// defaults, until the model has read those its store keeps, as it checks
  /// the library at launch (`open()`) or with a Scan, or the User changes
  /// one, on the Settings screen, or resets them all (`resetTheSettings()`).
  ///
  /// Each change groups and ranks the Photos grouped last again at once,
  /// without a Scan, from the Distances kept when they were grouped, off the
  /// main actor, and publishes their Photo Groups once it has them; and it
  /// saves the settings in the store, each change after the one before
  /// (`waitUntilTheSettingsApply()`). It groups again one grouping at a time:
  /// changes that come while one is under way, as while the User moves a
  /// slider, wait for it, which publishes what it found all the same, so that
  /// the Photo Groups change while the slider moves; then it groups again
  /// with the settings as they are. A Decision whose Photo Group a change
  /// takes Photos from or adds Photos to waits, as after a Scan, and applies
  /// again once the Photo Group holds its Photos again. A change made before
  /// the model has read the settings its store keeps takes their place.
  /// Settings the store cannot save apply all the same, as long as the app
  /// runs.
  public var settings: Settings {
    get { appliedSettings }
    set {
      guard newValue != appliedSettings else { return }
      appliedSettings = newValue
      hasReadTheStoredSettings = true
      regroup()
      saveTheSettings()
    }
  }

  /// Returns every setting to its default at once, those under Advanced too,
  /// as "Reset to Defaults" on the Settings screen does once the User
  /// confirmed it: a change of `settings`, which groups and ranks again and
  /// is saved like any other. A reset before the model has read the settings
  /// its store keeps takes their place, as a change does.
  public func resetTheSettings() {
    guard hasReadTheStoredSettings else {
      // Until then the model holds the defaults already, which the settings
      // the store keeps would replace once read.
      hasReadTheStoredSettings = true
      saveTheSettings()
      return
    }
    settings = Settings()
  }

  /// The settings grouping and ranking take now: `settings`.
  private var appliedSettings = Settings()
  /// Whether the model has read the settings the store keeps, or the User
  /// changed one, or reset them all (`resetTheSettings()`), before it did.
  private var hasReadTheStoredSettings = false
  /// The settings the Photo Groups published were grouped with: the
  /// defaults before the first grouping.
  private var publishedSettings = Settings()
  /// The grouping again under way, of the Photos grouped last, with the
  /// settings as they were when it started: one at a time.
  private var regrouping: Task<Void, Never>?
  /// The saving of the settings, each change after the one before, so that
  /// the store keeps the last.
  private var savingSettings: Task<Void, Never>?
  /// The Photo Groups published last that are yet to be saved, where they
  /// wait for the saving of those published before.
  private var photoGroupsToSave: [PhotoGroup]?
  /// The saving of the Photo Groups published, while it is under way.
  private var savingPhotoGroups: Task<Void, Never>?

  /// Whether the Photo Groups are of only some of the library's Photos: those
  /// of a Scan that stopped, cancelled or paused, before it was done with
  /// every Photo. The screen marks them as partial, with how many Photos were
  /// analyzed out of how many.
  public var isPartial: Bool {
    (scanState == .cancelled || scanState == .paused) && photosDone < photosInLibrary
  }

  /// The Photos last grouped, with the Distances of every pair of them that
  /// the loosest similarity threshold can need, kept so that grouping them
  /// again after a changed setting only filters them (spec 0002, Grouping),
  /// and the Analyses those were computed from.
  private var lastGrouping = LastGrouping()
  /// How many times the model has kept the Photos it grouped as
  /// `lastGrouping`, so that a grouping again of Photos it no longer keeps
  /// publishes nothing.
  private var groupingsKept = 0

  /// Whether the app keeps the screen from locking: while a Scan runs, and
  /// only then, so that the Scan keeps going while the User watches it. A
  /// Check keeps no screen awake.
  public var keepsScreenAwake: Bool {
    scanState == .running
  }

  /// Whether the screen shows its empty state, which says what the app does
  /// and offers the Scan, in place of the Scan's status and the Photo
  /// Groups: before the first complete Scan, while no Scan has run since the
  /// app started and no Photo Groups show, once the library check is up to
  /// date, so that it never shows while the Photo Groups of the last Scan
  /// may still be formed. Under Access that lets a Scan read nothing, as
  /// where iOS asks for it again since a complete Scan, it counts as before
  /// the first (`showsTheLastCompleteScan`).
  public var showsEmptyState: Bool {
    scanState == .idle && photoGroups.isEmpty && libraryCheck == .upToDate
      && !showsTheLastCompleteScan
  }

  /// Whether the screen says "No similar photos found": once the last Scan
  /// was complete and no Photo Group shows, and only while the library check
  /// is up to date, since while it checks, the Photo Groups may still change;
  /// and only under Access that lets a Scan read the library
  /// (`showsTheLastCompleteScan`).
  public var showsNoSimilarPhotosFound: Bool {
    showsTheLastCompleteScan && photoGroups.isEmpty && libraryCheck == .upToDate
  }

  /// Whether the last Scan was complete, and the screen shows what it found:
  /// under Access that lets a Scan read the library, as the model publishes
  /// the Photo Groups the store keeps only then. Where iOS asks for Access
  /// again, as after the User reset the iPhone's privacy settings, the app
  /// knows nothing of the library as it is, and says so by the screen before
  /// the first Scan, whose "Find Similar Photos" asks for Access.
  private var showsTheLastCompleteScan: Bool {
    lastScanOutcome == .complete && access.letsAScanRead
  }

  /// Whether the screen offers the Scan with "Find Similar Photos": where
  /// `scan()` starts one, once the library check is up to date, so that the
  /// User sees the Photo Groups as the library holds them first.
  public var offersAScan: Bool {
    canStartScan && libraryCheck == .upToDate
  }

  /// Whether the User was asked, or cannot be, and a Scan reads nothing of
  /// the library: under denied or restricted Access, which no request of the
  /// app changes. The screen then explains why nothing can be scanned, and
  /// offers no Scan.
  public var isWithoutAccess: Bool {
    access != .notYetAsked && !access.letsAScanRead
  }

  /// Whether `scan()` starts a Scan, and so whether the screen offers it:
  /// while no Scan runs and none is paused, since the app's return resumes a
  /// paused one, while the Access lets a Scan read the library or the User
  /// has not yet been asked, but not while they are, and while no deletion
  /// is under way.
  public var canStartScan: Bool {
    scanState != .running && scanState != .paused && !isAskingForAccess && !isWithoutAccess
      && deletionStep == nil
  }

  private let library: any PhotoLibrary
  private let analyzer: any PhotoAnalyzer
  private let store: any LibraryModelStore
  private let analysisVersion: Int
  /// What submits the continued task of a Scan that the User started with a
  /// tap; none where the app has none, and every Scan runs as one whose task
  /// iOS refused.
  private let continuedTasks: (any ContinuedTaskScheduler)?
  /// The continued task of the running Scan, while iOS runs it: from when
  /// iOS runs the task of a Scan that the User started with a tap, until the
  /// Scan stops, or iOS ends the task. While there is one, the app's leaving
  /// does not pause the Scan (`pause()`).
  private var continuedTask: (any ContinuedTask)?
  /// The Scan whose continued task iOS ended last, which may come before
  /// the model learns that the task runs.
  private var scanWhoseContinuedTaskIOSEnded: Task<Bool, Never>?
  /// Whether the app is away: it left the foreground (`pause()`), and has
  /// not opened since (`open()`, `resume()`).
  private var isAway = false

  /// The User's Decisions: those the store kept, once the model has read
  /// them, and those made since. Each change publishes `photoGroups` with
  /// them.
  private var decisions = Decisions() {
    didSet { applyTheDecisions() }
  }
  /// Whether the model has read the Decisions the store keeps.
  private var hasReadTheStoredDecisions = false
  /// The saving of the Decisions made, each after the one made before, so
  /// that the store keeps the last one made on the same Photos.
  private var savingDecisions: Task<Void, Never>?

  /// A model of the library, which analyzes with the analyzer and keeps the
  /// Analyses, the User's Decisions and the settings in the store. Its
  /// Analyses carry `analysisVersion`, and a Scan analyzes again each Photo
  /// whose Analysis carries another, as the app does once
  /// `Analysis.currentVersion` is raised. A Scan that the User starts with a
  /// tap it submits to `continuedTasks` as a continued task; without them, it
  /// runs each as one whose task iOS refused.
  public init(
    library: any PhotoLibrary, analyzer: any PhotoAnalyzer, store: any LibraryModelStore,
    analysisVersion: Int = Analysis.currentVersion,
    continuedTasks: (any ContinuedTaskScheduler)? = nil
  ) {
    self.library = library
    self.analyzer = analyzer
    self.store = store
    self.analysisVersion = analysisVersion
    self.continuedTasks = continuedTasks
    access = library.access
  }

  /// How many Photos a Scan analyzes at once.
  private static let analysesAtOnce = 4
  /// How many new Analyses a Scan saves together.
  private static let batchSize = 100

  /// The running Scan, or the last one, which may still be waiting for its
  /// analyses under way after it stopped. It returns whether the Scan is
  /// complete.
  private var scanTask: Task<Bool, Never>?

  /// Runs a Scan, and returns once it has stopped: complete, cancelled or
  /// paused. Where `canStartScan` is false, it does nothing.
  ///
  /// Where the User has not yet been asked for Access, the first Scan asks
  /// for full Access, and runs only once they grant full or limited Access;
  /// it never asks again, and no other call of the model asks.
  ///
  /// A Scan first reconciles the library with the stored Analyses: it
  /// analyzes only the Photos without an Analysis of the Photo as it is, so
  /// that it continues where the last Scan stopped, and deletes the Analyses
  /// that describe no Photo of the library as it is. It analyzes those Photos
  /// up to `analysesAtOnce` at a time and off the main actor, publishing its
  /// counts and progress as each Photo completes, and saves the Analyses in
  /// batches of `batchSize`, and the rest when it stops. A Photo that fails
  /// does not stop it. Once it has analyzed every Photo it could, it groups
  /// the Photos into Photo Groups from their Analyses, off the main actor,
  /// and only then is complete. A Scan that stops before groups the Photos it
  /// has Analyses of all the same.
  ///
  /// The store keeps the last Scan's outcome (`lastScanOutcome`): unfinished
  /// from its start, then complete, cancelled by the User, or unfinished
  /// where it paused. Once it has read the library, the library check is up
  /// to date.
  ///
  /// A Check under way stops, as a pause stops it, and the Scan reads the
  /// store once it has saved what it analyzed.
  ///
  /// The Scan is the User's tap (spec 0002, The Scan in the background): as
  /// it starts, it is submitted as a continued task, which shows its
  /// progress once it has read the library, as each Photo is done, so that
  /// it goes on as the app leaves the foreground while iOS runs the task
  /// (`pause()`). Where iOS refuses the task, the Scan runs as before, and
  /// pauses as the app leaves. Where iOS ends it while the app is away, the
  /// Scan pauses, and resumes as the app opens; in the foreground, it goes
  /// on, and pauses once the app leaves. The model ends the task once the
  /// Scan has stopped and the store keeps what the screen shows: complete, or
  /// not, where the User cancelled the Scan or it paused.
  public func scan() async {
    guard canStartScan else { return }
    if access == .notYetAsked {
      isAskingForAccess = true
      access = await library.requestFullAccess()
      isAskingForAccess = false
      guard access.letsAScanRead else { return }
    }
    await start(tapped: true)
  }

  /// Cancels the running Scan. Its state is cancelled at once, it starts no
  /// further analysis, and it saves every Analysis made at once. It stops
  /// once the analyses under way have ended, after counting and saving those
  /// that made an Analysis all the same, and grouping the Photos it has
  /// Analyses of. Without a running Scan, it does nothing.
  public func cancel() {
    stop(as: .cancelled)
  }

  /// Pauses the running Scan, as the app does when it leaves the foreground:
  /// it stops as `cancel()` stops it, but its state is paused, so that
  /// `resume()` starts it again. A Scan whose continued task iOS runs goes on
  /// instead, until iOS ends the task while the app is away, which pauses it
  /// then (`scan()`). Without a running Scan, it does nothing to the Scan.
  ///
  /// It pauses the library check under way too, and so the Check it runs,
  /// which stops as a Scan stops, after saving what it analyzed: the library
  /// check stays checking, and the next opening checks the library again,
  /// so that its Check continues where this one stopped (`open()`).
  public func pause() {
    isAway = true
    if continuedTask == nil { stop(as: .paused) }
    checking?.cancel()
  }

  /// Resumes a paused Scan, as the app does when it returns to the
  /// foreground: it runs a Scan, which continues where the paused one
  /// stopped, and returns once that has stopped. No tap started it, so it
  /// has no continued task, and pauses as the app leaves. Without a paused
  /// Scan, it does nothing.
  ///
  /// It first reads the Access again, as `refreshAccess()` does, since the
  /// User may have changed it in Settings while the app was away. Where that
  /// lets a Scan read nothing, the Scan stays paused, until a later return
  /// finds the Access back.
  public func resume() async {
    isAway = false
    guard scanState == .paused else { return }
    refreshAccess()
    guard access.letsAScanRead else { return }
    await start()
  }

  /// Reads the Access again, as the app does when it returns to the
  /// foreground, since the User may have changed it in Settings meanwhile.
  /// It asks the User nothing.
  public func refreshAccess() {
    access = library.access
  }

  /// Opens the model, as the app does at launch and on each return to the
  /// foreground (spec 0002, The Library Model), and returns once the library
  /// check is up to date, or a pause stopped it.
  ///
  /// At launch, it first publishes the last Scan's outcome and the Photo
  /// Groups the store keeps, with the Decisions it keeps, before it reads
  /// anything else: the Photo Groups the model last published, as they were
  /// grouped then. A store of a version without them holds none, and an
  /// outcome of none yet.
  ///
  /// Then, and on each return, it reads the Access again, as
  /// `refreshAccess()` does, and checks the library: while it checks, the
  /// Photo Groups can be opened and changed. It reads the library's Photos
  /// and drops those that are gone from the Photo Groups, and those edited
  /// since their Analyses, without analyzing anything: it groups the Photos
  /// grouped last again from the Distances kept, or, where it has kept none
  /// since launch, the library's Photos from the Analyses the store keeps,
  /// those that describe them as they are, so that a Photo Group left with
  /// one Photo is gone. Where the Access lets a Scan read nothing, or the User
  /// has not yet been asked, it reads the settings alone, and asks nothing.
  /// Where a Scan groups the Photos before it ends, it publishes nothing:
  /// the Scan read the library itself.
  ///
  /// Where the last Scan was complete, the library check is a Check (spec
  /// 0002, The Scan in the background): once it has dropped the Photos that
  /// are gone, it analyzes the Photos new to the library and those edited
  /// since their Analyses, as a Scan does, and groups the Photos again, and
  /// is checking until then. An unchanged library it analyzes nothing of. It
  /// shows only as the library check checking: the Scan's state, its
  /// progress and its outcome stay as they are, and it keeps no screen
  /// awake. A pause stops it, and the next opening continues it. After a
  /// Scan the User cancelled, and before the first, it analyzes nothing.
  ///
  /// Each opening checks the library after the one before it, and the
  /// library check is checking until the last of them is done. Where two
  /// come at once, the second reads the library once the first has.
  ///
  /// A paused Scan it resumes in place of the check, as `resume()` does, and
  /// returns once that has stopped; and so it does at launch with a Scan the
  /// store keeps unfinished, which a pause stopped before iOS terminated the
  /// app, or which ran as the app ended, under Access that lets a Scan read
  /// the library. Neither has a continued task (`resume()`). While a Scan
  /// runs, it checks nothing, as when it goes on in its continued task while
  /// the app was away.
  public func open() async {
    isAway = false
    let reading = readingTheStore ?? Task { await publishWhatTheStoreKeeps() }
    readingTheStore = reading
    await reading.value
    refreshAccess()
    switch scanState {
    case .running: return
    case .paused: await resume()
    // The store keeps a Scan unfinished that a pause stopped before iOS
    // terminated the app, or that ran as the app ended.
    case .idle where lastScanOutcome == .unfinished && access.letsAScanRead: await start()
    case .idle, .cancelled, .complete: await checkTheLibrary()
    }
  }

  /// What `run(_:)` runs.
  private enum Run {
    /// A Scan, which shows as running, with its progress, and keeps its
    /// outcome.
    case scan
    /// A Check, which the library check runs, and which shows only as the
    /// library check checking.
    case check
  }

  /// Publishes what the store keeps for the launch, as the app does at
  /// launch: the last Scan's outcome, and the Photo Groups, with the
  /// Decisions it keeps; no Photo Group where the Access lets a Scan read
  /// nothing. Where a Scan started since, it publishes nothing.
  private func publishWhatTheStoreKeeps() async {
    let outcome = try? await store.scanOutcome()
    var stored: [PhotoGroup]?
    if access.letsAScanRead {
      stored = try? await store.photoGroups()
      await readTheStoredDecisions()
    }
    // A Scan that started meanwhile has its own outcome, and reads the
    // library itself.
    guard scanState == .idle else { return }
    if let outcome { lastScanOutcome = outcome }
    if let stored { grouped = stored }
  }

  /// Checks the library, after any check under way, which read it before
  /// the app last opened: until then, the library check is checking. Where
  /// the last Scan was complete, it runs a Check; otherwise it drops the
  /// Photos that are gone alone. A check that a pause stops leaves the library
  /// check checking.
  private func checkTheLibrary() async {
    libraryCheck = .checking
    let earlier = checking
    let check = Task {
      await earlier?.value
      // Paused before it started.
      guard !Task.isCancelled else { return }
      guard lastScanOutcome == .complete, access.letsAScanRead else {
        await dropThePhotosThatAreGone()
        return
      }
      isRunningACheck = true
      await run(.check)
      isRunningACheck = false
    }
    checking = check
    await check.value
    // A check that a pause stopped is not done.
    guard checking == check, !check.isCancelled else { return }
    checking = nil
    libraryCheck = .upToDate
  }

  /// Reads the library's Photos, and groups them again without those that
  /// are gone, as `open()` checks the library.
  private func dropThePhotosThatAreGone() async {
    await readTheStoredSettings()
    guard access.letsAScanRead else { return }
    let kept = groupingsKept
    let photos = await library.photos()
    await readTheStoredDecisions()
    guard kept > 0 else {
      await publishPhotoGroups(
        of: photos, from: analyses(describing: photos, in: await storedAnalyses()),
        unless: { groupingsKept != kept })
      return
    }
    let amongThem = lastGrouping.among(photos)
    let settings = settings
    let regrouped = await amongThem.grouped(with: settings)
    guard groupingsKept == kept else { return }
    publish(regrouped, of: amongThem, groupedWith: settings)
  }

  /// Toggles the Keep mark of the Photo in the Photo Group, as the User does
  /// with its checkmark on the Photo Group screen or in the full-screen view,
  /// and saves the User's Decision that the toggle makes
  /// (`PhotoGroup.decisionToggling(_:)`): it returns once the store has
  /// saved it, or could not, and the Decision applies at once. The first
  /// toggle in a Photo Group without a Decision starts from its Suggestion's
  /// Keepers. The Decision is unreviewed: a Photo Group the User reviewed is
  /// to review again until the next Done (`confirm(_:)`). A Decision the
  /// store cannot save applies all the same, as long as the app runs, and is
  /// gone at its next launch, where the Photo Group's Suggestion applies
  /// again; nothing on the screens says so, as spec 0001 decides nothing on a
  /// store that fails. Unlike an Analysis the store cannot save, which a
  /// later Scan makes again, nothing makes it again.
  ///
  /// A favorite's mark stays, and so does that of the Photo Group's last
  /// Keeper: it returns why, changes nothing, and saves nothing. Where the
  /// model has no Photo Group of exactly those Photos, or the Photo is none
  /// of them, it does nothing.
  @discardableResult
  public func toggleKeeper(_ photoID: Photo.ID, in photoGroupID: PhotoGroup.ID) async
    -> KeeperMarkRefusal?
  {
    guard let photoGroup = photoGroups.first(where: { $0.id == photoGroupID }),
      let toggled = photoGroup.decisionToggling(photoID)
    else { return nil }
    switch toggled {
    case .failure(let refusal):
      return refusal
    case .success(let decision):
      decisions.insert(decision)
      await save(decision)
      return nil
    }
  }

  /// Confirms the Photo Group's Keepers, as the User does with Done on its
  /// screen: it saves them as a reviewed Decision on exactly its Photos, also
  /// where the User changed none, and returns once the store has saved it,
  /// or could not; the Decision applies at once, and so the Photo Group is
  /// reviewed until its Photos change, or the User toggles Keep in it. A
  /// review the store cannot save applies all the same, as a toggle's
  /// Decision does (`toggleKeeper(_:in:)`). Where the model has no Photo
  /// Group of exactly those Photos, it does nothing.
  public func confirm(_ photoGroupID: PhotoGroup.ID) async {
    await review(photoGroupID, with: \.decisionConfirmingItsKeepers)
  }

  /// Keeps every Photo of the Photo Group, as the User does with Keep All on
  /// its screen: it saves a reviewed Decision on exactly its Photos, whose
  /// Keepers are all of them, and returns as `confirm(_:)` does. Where the
  /// model has no Photo Group of exactly those Photos, it does nothing.
  public func keepAll(_ photoGroupID: PhotoGroup.ID) async {
    await review(photoGroupID, with: \.decisionKeepingAll)
  }

  /// Saves the reviewed Decision that the Photo Group identified makes, as
  /// `confirm(_:)` and `keepAll(_:)` do; where the model has no Photo Group
  /// of exactly those Photos, it does nothing.
  private func review(
    _ photoGroupID: PhotoGroup.ID, with reviewedDecision: (PhotoGroup) -> Decision
  ) async {
    guard let photoGroup = photoGroups.first(where: { $0.id == photoGroupID }) else { return }
    let decision = reviewedDecision(photoGroup)
    decisions.insert(decision)
    await save(decision)
  }

  /// A thumbnail of the Photo for the screens, as the library hands it to a
  /// Scan: from the iPhone, or else from iCloud Photos. Nil where none comes.
  public func thumbnail(of photo: Photo) async -> CGImage? {
    try? await library.thumbnail(of: photo).image
  }

  /// The Photo's Original for the full-screen view, the only screen that
  /// shows one: the Photo at its full size, upright, as the library loads it,
  /// with network access allowed, so that iOS fetches it from iCloud Photos
  /// where the iPhone lacks it. No other call of the model asks for one, and
  /// a Scan never does. Nil where none comes, and where its task is
  /// cancelled, as once the view closes, which ends the request at once.
  public func original(of photo: Photo) async -> CGImage? {
    try? await library.original(of: photo)
  }

  /// Returns once the Photo Groups the model publishes are grouped with the
  /// settings as they are, and the store has saved them, or could not: at
  /// once, unless a change of `settings` is under way. The app waits with it
  /// in the background, where iOS would otherwise suspend it before it has
  /// saved them.
  public func waitUntilTheSettingsApply() async {
    while true {
      let (regrouping, savingSettings) = (regrouping, savingSettings)
      await regrouping?.value
      await savingSettings?.value
      // A change made meanwhile has its own.
      if regrouping == self.regrouping && savingSettings == self.savingSettings { return }
    }
  }

  /// Returns once the store has saved what the start screen shows at the
  /// next launch, before anything else is read, or could not: the Photo
  /// Groups the model published last, as it saves those of each grouping,
  /// and the last Scan's outcome. The app waits with it in the background,
  /// where iOS would otherwise suspend it before the store has saved them.
  public func waitUntilTheStoreKeepsWhatItShows() async {
    while let saving = savingPhotoGroups {
      await saving.value
    }
    await savingOutcome?.value
  }

  /// Returns once the running Scan, or the last one, has stopped, as
  /// `scan()` does: a paused or cancelled one once its analyses under way
  /// have ended, after saving what it analyzed and grouping the Photos it
  /// has Analyses of; and so has the library check under way, with its Check,
  /// which a pause stops as it stops a Scan. Without either, it returns at
  /// once. The app waits with it in the background, where iOS would otherwise
  /// suspend it before a paused Scan, or Check, has saved, and where a Scan
  /// goes on in its continued task until it stops.
  public func waitUntilTheScanStops() async {
    _ = await scanTask?.value
    await checking?.value
  }

  /// Runs the Scan of `scan()` and `resume()`, and of `open()` where it
  /// resumes one: `tapped` where the User started it with a tap, so that it
  /// goes on in the background where iOS runs its continued task.
  private func start(tapped: Bool = false) async {
    scanState = .running
    // Until it ends otherwise, as where the app ends while it runs.
    keep(.unfinished)
    let stopped = scanTask
    // A Check under way stops, as a pause stops it: this Scan takes its
    // place.
    let check = isRunningACheck ? checking : nil
    check?.cancel()
    let task = Task {
      // A stopped Scan, or Check, saves what it analyzed before this one
      // reads the store.
      _ = await stopped?.value
      await check?.value
      return await run(.scan)
    }
    scanTask = task
    if tapped { submitTheContinuedTask(of: task) }
    _ = await task.value
  }

  /// Submits the continued task of the Scan given, which the User started
  /// with a tap, so that the Scan goes on once they leave the app while iOS
  /// runs the task; and ends the task once the Scan has stopped and the store
  /// keeps what the screen shows, so that iOS may suspend the app then.
  private func submitTheContinuedTask(of scan: Task<Bool, Never>) {
    guard let continuedTasks else { return }
    Task {
      guard
        let task = await continuedTasks.submit(whenIOSEndsIt: {
          self.iOSEndedTheContinuedTask(of: scan)
        })
      else { return }
      // Not one iOS ended already, nor one of a Scan that stopped.
      if scanTask == scan, scanState == .running, scanWhoseContinuedTaskIOSEnded != scan {
        continuedTask = task
        showTheProgress()
      }
      let complete = await scan.value
      await waitUntilTheStoreKeepsWhatItShows()
      task.end(complete: complete)
    }
  }

  private func stop(as state: ScanState) {
    guard scanState == .running else { return }
    scanState = state
    keep(state == .cancelled ? .cancelledByTheUser : .unfinished)
    progress = nil
    scanTask?.cancel()
  }

  /// Takes the continued task of the Scan given as ended by iOS: where the
  /// app is away, the Scan pauses, as one without a task does when the app
  /// leaves, and counts as unfinished; in the foreground, it goes on, and
  /// pauses once the app leaves.
  private func iOSEndedTheContinuedTask(of scan: Task<Bool, Never>) {
    scanWhoseContinuedTaskIOSEnded = scan
    guard scanTask == scan, continuedTask != nil else { return }
    continuedTask = nil
    if isAway { stop(as: .paused) }
  }

  /// Shows the running Scan's progress in its continued task, where iOS runs
  /// one, once the Scan has read the library: the Photos it is done with,
  /// of the library's.
  private func showTheProgress() {
    guard progress != nil else { return }
    continuedTask?.show(ScanProgress(photosDone: photosDone, of: photosInLibrary))
  }

  /// Takes the outcome as the last Scan's, and saves it, after the outcomes
  /// taken before, so that the store keeps the last.
  private func keep(_ outcome: ScanOutcome) {
    lastScanOutcome = outcome
    let (earlier, store) = (savingOutcome, store)
    savingOutcome = Task {
      await earlier?.value
      // An outcome that cannot be saved still shows, until the app ends.
      try? await store.save(outcome)
    }
  }

  /// The Scan of `scan()`, in its task, which a stop cancels; or the Check of
  /// `open()`, in the library check's task, which a pause, or a Scan that
  /// starts, cancels. Once cancelled, it changes no state of the model but
  /// its Photos, its counts and its Photo Groups as what it read from the
  /// library and the store gives them, where it stopped before it published
  /// them, the counts of the analyses under way that end all the same, and
  /// the Photo Groups it groups once it has stopped. A Check changes neither
  /// the Scan's state, nor its progress, nor its outcome, nor the library
  /// check, which the library check sets once the Check is done.
  ///
  /// It returns whether it is complete, so that the continued task of a Scan
  /// ends as complete or not: false where it stopped before.
  @discardableResult
  private func run(_ run: Run) async -> Bool {
    await readTheStoredSettings()
    let photos = await library.photos()
    // Without the store's Analyses, every Photo is analyzed again.
    let stored = await storedAnalyses()
    let upToDate = analyses(describing: photos, in: stored)
    let described = Set(upToDate.map(\.photoID))
    let toAnalyze = photos.filter { !described.contains($0.id) }
    // Until this Scan is complete or has stopped, the Photo Groups grouped
    // last show, less every Photo that is gone, so that none shows a Photo
    // that is gone (spec 0001, user story 15), and less every Photo edited
    // since, whose kept Distances are not those of its feature print as it is
    // (spec 0002, Grouping): grouped again from the kept Distances, among the
    // Photos this Scan read. Where the model has grouped none since launch,
    // as where the app resumes a Scan or runs a Check as it launches, they
    // are grouped from the stored Analyses that describe the Photos as they
    // are.
    let groupedFromTheStore = groupingsKept == 0
    let amongThem =
      groupedFromTheStore
      ? LastGrouping(await Grouping.keptDistances(of: upToDate), of: photos, from: upToDate)
      : lastGrouping.among(photos)
    let settings = settings
    let regrouped = await amongThem.grouped(with: settings)
    await readTheStoredDecisions()
    // Published even by a Scan that stopped while it read or grouped: they
    // are what the library and the store hold. Published together, so that
    // no Photo Group shows a Photo that the counts no longer hold.
    self.photos = photos
    photosAnalyzed = photos.count - toAnalyze.count
    // Those not analyzed are tried again, and so counted afresh.
    photosNotAnalyzed = 0
    publish(regrouped, of: amongThem, groupedWith: settings)
    // They hold no Photo that is gone, as a library check would leave them. A
    // Check is the library check's own, which checks until it is done.
    if run == .scan { libraryCheck = .upToDate }
    guard !Task.isCancelled else {
      if !groupedFromTheStore { await publishPhotoGroups(of: photos, from: upToDate) }
      return false
    }
    if run == .scan { progress = share(photosDone, of: photosInLibrary) }
    // Every Analysis but those that still describe their Photo: those of the
    // Photos that are gone, and of those to analyze, so that one that fails
    // keeps none of how it looked before. Deleted before the Scan saves any
    // Analysis, so that none it saves is deleted.
    await delete(analysesOf: Set(stored.keys).subtracting(described))
    let library = library
    let analyzer = analyzer
    let analysisVersion = analysisVersion
    let made = await withTaskGroup(of: Step.self) { group in
      // Ends once the Scan stops, so that it saves what it analyzed then,
      // and not only once an analysis under way ends; or once it has nothing
      // left to analyze.
      group.addTask {
        await untilCancelled()
        return .stopped
      }
      var waiting = toAnalyze.makeIterator()
      var underWay = 0
      // A stopped Scan starts no further analysis.
      func analyzeNext() {
        guard !Task.isCancelled, let photo = waiting.next() else { return }
        underWay += 1
        group.addTask {
          .analyzed(
            await Self.analyze(
              photo, library: library, analyzer: analyzer, version: analysisVersion))
        }
      }
      for _ in 0..<Self.analysesAtOnce {
        analyzeNext()
      }
      if underWay == 0 { group.cancelAll() }
      var unsaved: [Analysis] = []
      var made: [Analysis] = []
      // A stopped Scan still takes every Analysis made: those made before the
      // stop that it had not yet taken, and those of the analyses under way
      // that end with one all the same.
      for await step in group {
        guard case .analyzed(let outcome) = step else {
          await save(unsaved)
          unsaved = []
          continue
        }
        underWay -= 1
        analyzeNext()
        if underWay == 0 { group.cancelAll() }
        switch outcome {
        case .analyzed(let analysis):
          unsaved.append(analysis)
          made.append(analysis)
          photosAnalyzed += 1
        case .failed:
          photosNotAnalyzed += 1
        case .cutShort:
          break
        }
        if run == .scan, !Task.isCancelled {
          progress = share(photosDone, of: photosInLibrary)
        }
        if unsaved.count == Self.batchSize {
          await save(unsaved)
          unsaved = []
        }
      }
      await save(unsaved)
      return made
    }
    // Grouped even once the Scan has stopped, before or while it groups, so
    // that the Photo Groups show the Photos it has Analyses of. Where it
    // analyzed none, those published once it read the library are grouped
    // from their Analyses already.
    if !made.isEmpty { await publishPhotoGroups(of: photos, from: upToDate + made) }
    guard !Task.isCancelled, run == .scan else { return false }
    progress = nil
    scanState = .complete
    keep(.complete)
    return true
  }

  /// The Analyses the store keeps, by their Photos' identifiers; none where
  /// it cannot hand them out.
  private func storedAnalyses() async -> [Photo.ID: Analysis] {
    Dictionary(
      ((try? await store.analyses()) ?? []).map { ($0.photoID, $0) }, uniquingKeysWith: { $1 })
  }

  /// The Analyses of those given that describe the Photos as they are, in
  /// the Photos' order: of each Photo since its last edit, and of the version
  /// a Scan analyzes with.
  private func analyses(describing photos: [Photo], in analyses: [Photo.ID: Analysis])
    -> [Analysis]
  {
    photos.compactMap { photo in
      guard let analysis = analyses[photo.id], analysis.describes(photo, version: analysisVersion)
      else { return nil }
      return analysis
    }
  }

  /// Groups the Photos from their Analyses off the main actor: it computes
  /// the Distances of their pairs that the loosest similarity threshold can
  /// need, keeps them, and publishes the Photo Groups found from them. Where
  /// `isOutdated` comes true while it computes, it publishes nothing.
  private func publishPhotoGroups(
    of photos: [Photo], from analyses: [Analysis], unless isOutdated: () -> Bool = { false }
  ) async {
    let distances = await Grouping.keptDistances(of: analyses)
    guard !isOutdated() else { return }
    let computed = LastGrouping(distances, of: photos, from: analyses)
    let settings = settings
    let found = await computed.grouped(with: settings)
    guard !isOutdated() else { return }
    publish(found, of: computed, groupedWith: settings)
  }

  /// Publishes the Photo Groups found of the Photos given, which it keeps as
  /// those grouped last, so that any grouping again under way, of the Photos
  /// it kept before, publishes nothing. Where the settings changed while they
  /// were found, it groups those Photos again with the settings as they are.
  private func publish(
    _ found: [PhotoGroup], of photos: LastGrouping, groupedWith settings: Settings
  ) {
    lastGrouping = photos
    groupingsKept += 1
    publish(found, groupedWith: settings)
    regroup()
  }

  /// Publishes the Photo Groups found with the settings given, and keeps
  /// them in the store.
  private func publish(_ found: [PhotoGroup], groupedWith settings: Settings) {
    grouped = found
    publishedSettings = settings
    save(found)
  }

  /// Saves the Photo Groups, after those published before, which it saves
  /// only where none were published since, so that the store keeps the last.
  private func save(_ photoGroups: [PhotoGroup]) {
    photoGroupsToSave = photoGroups
    guard savingPhotoGroups == nil else { return }
    let store = store
    savingPhotoGroups = Task {
      while let photoGroups = photoGroupsToSave {
        photoGroupsToSave = nil
        // Photo Groups that cannot be saved still show, until the app ends;
        // at the next launch, those grouped from the stored Analyses show
        // once they are grouped.
        try? await store.save(photoGroups)
      }
      savingPhotoGroups = nil
    }
  }

  /// Groups the Photos grouped last again with the settings as they are, off
  /// the main actor, and publishes their Photo Groups, where those published
  /// were grouped with other settings. Where a grouping again is under way,
  /// it waits for that one, which publishes what it found, unless a Scan's
  /// Photos took the place of its own meanwhile, and then groups again where
  /// the settings changed since; so that one grouping runs at a time, and
  /// while the settings change faster than it ends, the Photo Groups still
  /// change each time it does. Before the model has grouped, it groups
  /// nothing, so that the Photo Groups the store kept stay shown at launch
  /// until the model groups the Photos with the settings as they are.
  private func regroup() {
    guard regrouping == nil, groupingsKept > 0, publishedSettings != settings else { return }
    let (photos, settings, kept) = (lastGrouping, settings, groupingsKept)
    regrouping = Task {
      let found = await photos.grouped(with: settings)
      regrouping = nil
      if kept == groupingsKept { publish(found, groupedWith: settings) }
      regroup()
    }
  }

  /// Reads the settings the store keeps, once, before the model first groups
  /// with them; where it keeps none, the model keeps those it has. Where the
  /// User changed one, or reset them all (`resetTheSettings()`), first, it
  /// reads none, and where the store cannot hand them out, a later call
  /// reads them again.
  private func readTheStoredSettings() async {
    guard !hasReadTheStoredSettings else { return }
    let stored: Settings?
    do {
      stored = try await store.settings()
    } catch {
      return
    }
    guard !hasReadTheStoredSettings else { return }
    hasReadTheStoredSettings = true
    guard let stored, stored != appliedSettings else { return }
    appliedSettings = stored
    regroup()
  }

  /// Saves the settings as they are, after the settings changed before, so
  /// that the store keeps the last.
  private func saveTheSettings() {
    let (earlier, store, settings) = (savingSettings, store, settings)
    savingSettings = Task {
      await earlier?.value
      // Settings that cannot be saved still apply, until the app ends.
      try? await store.save(settings)
    }
  }

  /// Publishes `grouped` as `photoGroups`, each with the Decision that
  /// applies to it: the one place that sets them.
  private func applyTheDecisions() {
    photoGroups = decisions.applied(to: grouped)
  }

  /// Reads the Decisions the store keeps, once, before the model first
  /// publishes Photo Groups: those made since take precedence. Where the
  /// store cannot hand them out, a later call reads them again.
  private func readTheStoredDecisions() async {
    guard !hasReadTheStoredDecisions, let stored = try? await store.decisions(),
      !hasReadTheStoredDecisions
    else { return }
    hasReadTheStoredDecisions = true
    decisions = Decisions(stored).merging(decisions)
  }

  /// Saves the Decision, after every Decision made before it, and returns
  /// once the store has saved it, or could not.
  private func save(_ decision: Decision) async {
    await changeTheStoredDecisions { try await $0.save(decision) }
  }

  /// Changes the Decisions the store keeps, after every change made before,
  /// and returns once the store has made it, or could not.
  private func changeTheStoredDecisions(
    _ change: @escaping @Sendable (any LibraryModelStore) async throws -> Void
  ) async {
    let earlier = savingDecisions
    let store = store
    let saving = Task {
      await earlier?.value
      // The Decisions apply as the model holds them all the same, until the
      // app ends.
      try? await change(store)
    }
    savingDecisions = saving
    await saving.value
  }

  /// What the model keeps of the Photos it last grouped: the Photos, the
  /// Distances it kept of them, and the Analyses those were computed from,
  /// of each Photo one, whose findings grouping takes beside the Distances,
  /// and which tell whose Distances they still are.
  private struct LastGrouping {
    /// The Photos, in creation order, as the library handed them out.
    private let photos: [Photo]
    private let distances: KeptDistances
    /// The Analyses, by their Photos' identifiers. Every Analysis the model
    /// groups carries the version it analyzes with.
    private let analyses: [Photo.ID: Analysis]

    /// None, as before the model has grouped.
    init() {
      self.init(photos: [], distances: KeptDistances(), analyses: [:])
    }

    /// The Photos given, with the Distances given, computed from the
    /// Analyses given.
    init(_ distances: KeptDistances, of photos: [Photo], from analyses: [Analysis]) {
      self.init(
        photos: photos, distances: distances,
        analyses: Dictionary(analyses.map { ($0.photoID, $0) }, uniquingKeysWith: { $1 }))
    }

    private init(photos: [Photo], distances: KeptDistances, analyses: [Photo.ID: Analysis]) {
      self.photos = photos
      self.distances = distances
      self.analyses = analyses
    }

    /// Its Distances and Analyses, among the Photos given in place of its
    /// own, as a Scan read them: a Photo whose Distances these are not takes
    /// no part, as one without an Analysis takes none; a pair of a Photo not
    /// given joins nothing.
    func among(_ photos: [Photo]) -> LastGrouping {
      LastGrouping(photos: photos, distances: distances, analyses: analyses)
    }

    /// Whether its Distances are those of the Photo as it is: computed from
    /// an Analysis made since its last edit. They are not those of a Photo
    /// edited since, even once a later Analysis describes it: they are those
    /// of how it looked before.
    func isOf(_ photo: Photo) -> Bool {
      analyses[photo.id]?.photoModificationDate == photo.modificationDate
    }

    /// The Photo Groups of its Photos, grouped again from its Distances with
    /// the settings given and ranked from its Analyses' findings, off the
    /// caller's actor, since the more pairs it keeps, the longer it takes. A
    /// Photo whose Distances these are not takes no part.
    @concurrent
    func grouped(with settings: Settings) async -> [PhotoGroup] {
      let asTheyAre = Set(photos.filter(isOf).map(\.id))
      let findings = analyses.filter { asTheyAre.contains($0.key) }.mapValues(\.findings)
      return Grouping.photoGroups(
        of: photos, findings: findings, distances: distances, settings: settings)
    }
  }

  /// What a task of a Scan's task group ends with: an analysis, or the watch
  /// for the Scan's stop.
  private enum Step: Sendable {
    case analyzed(Outcome)
    case stopped
  }

  /// The share `part` is of `whole`, from 0 to 1; 0 of a library without a
  /// Photo.
  private func share(_ part: Int, of whole: Int) -> Double {
    whole == 0 ? 0 : Double(part) / Double(whole)
  }

  private func save(_ analyses: [Analysis]) async {
    guard !analyses.isEmpty else { return }
    // Analyses that cannot be saved are lost, not the Scan: a later Scan makes
    // them again.
    try? await store.save(analyses)
  }

  private func delete(analysesOf photoIDs: Set<Photo.ID>) async {
    guard !photoIDs.isEmpty else { return }
    // Analyses that cannot be deleted stay, not the Scan: a later Scan deletes
    // them, and until then a Scan replaces each it analyzes again.
    try? await store.deleteAnalyses(of: photoIDs)
  }

  /// What analyzing one Photo came to.
  private enum Outcome: Sendable {
    /// The Photo got its Analysis.
    case analyzed(Analysis)
    /// The Photo got no Analysis, since its thumbnail did not come even with
    /// network access, or the analyzer could not analyze it.
    case failed
    /// A stop cancelled the Photo's thumbnail or its analysis under way,
    /// which ended without one. The Photo did not fail.
    case cutShort
  }

  /// Analyzes the Photo's thumbnail: the one on the iPhone, or, where the
  /// iPhone holds none, the one the library fetched from iCloud. Its Analysis
  /// carries the version given.
  private nonisolated static func analyze(
    _ photo: Photo, library: any PhotoLibrary, analyzer: any PhotoAnalyzer, version: Int
  ) async -> Outcome {
    guard let thumbnail = try? await library.thumbnail(of: photo),
      let findings = try? await analyzer.analyze(thumbnail.image)
    else {
      // A stop cancels the thumbnails and analyses under way, which then end
      // without one.
      return Task.isCancelled ? .cutShort : .failed
    }
    return .analyzed(
      Analysis(
        photoID: photo.id, photoModificationDate: photo.modificationDate, version: version,
        findings: findings, madeAt: .now))
  }
}
