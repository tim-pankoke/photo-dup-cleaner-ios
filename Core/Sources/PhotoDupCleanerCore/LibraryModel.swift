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
    /// task that iOS ran, or iOS ended the task while the app was away, or
    /// the app returned under Access that lets a Scan read nothing while the
    /// Scan went on; the Scan stopped after saving what it analyzed. The
    /// app's return resumes it, without a continued task, once the Access
    /// lets it read the library. The state lives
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
    /// Scan was complete, may lack the Photos new to the library, and group
    /// those edited since by how they looked before, until the Check has
    /// analyzed them and grouped the Photos again. The screen says "Checking
    /// for changes…" (`showsCheckingForChanges`). Leaving the foreground
    /// leaves it checking, until the app opens again.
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
  /// The saving of what the last Scan left: its Scan outcome, and the Photos
  /// not analyzed that it, and each Check since, left to the next Scan
  /// (`leaveToTheNextScan(_:)`), each after the one before, so that the
  /// store keeps the last.
  private var savingTheLastScan = OneAfterTheOther()
  /// The Photos that the last complete Scan, and each Check since, could not
  /// analyze, each with its modification date then, which a Check leaves to
  /// the next Scan as long as they are as they were then: as the store keeps
  /// them, once a Check has read them, or as a Scan, or a Check, left them
  /// since. Nil before either. A store of a version that kept none holds
  /// none, and so the first Check after that update tries them once.
  private var photosLeftToTheNextScan: [Photo.ID: Date]?
  /// The reading of what the store keeps for the launch, which the first
  /// `open()` starts.
  private var readingTheStore: Task<Void, Never>?
  /// Whether the app left the foreground since it last opened the model
  /// (`leaveTheForeground()`), so that the next `open()` is a return: whether
  /// the app is away, where a Scan whose continued task iOS ends pauses.
  private var hasLeftTheForeground = false
  /// The library checks, each after the one before, each with its Check
  /// where the last Scan was complete. Leaving the foreground stops the
  /// last, and so every library check but the last is stopped, or stopping.
  private var libraryChecks = OneAfterTheOther()
  /// Whether a library check runs its Check, which a Scan that starts stops.
  private var isRunningACheck = false

  /// Whether the first Scan waits for the User's answer to its request for
  /// full Access, while iOS's alert, or the Stand-ins', asks them.
  public private(set) var isAskingForAccess = false

  public private(set) var scanState = ScanState.idle {
    // Only a running Scan goes on in its continued task.
    didSet { if scanState != .running { continuedTaskOfTheScan.scanStopped() } }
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
  /// the store held one of when that Scan, or Check, read it, and those
  /// analyzed since. A Photo edited since its Analysis, or whose Analysis
  /// carries another version, counts once it is analyzed again.
  public private(set) var photosAnalyzed = 0
  /// The Photos of those that Scan, or Check, could not analyze, and that so
  /// have no Analysis: their thumbnail did not come, even with network
  /// access, or the analyzer could not analyze it. The next Scan tries them
  /// again, and counts afresh. A Check counts those that the last Scan, or a
  /// Check since, could not analyze, and that it leaves to the next Scan,
  /// with those it could not analyze itself.
  public private(set) var photosNotAnalyzed = 0
  /// How many of `photos` that Scan, or Check, is done with: those analyzed,
  /// and those not analyzed. A running Scan's progress is their share.
  public var photosDone: Int {
    photosAnalyzed + photosNotAnalyzed
  }
  /// How far the running Scan has come, from 0 to 1: the share of the
  /// library's Photos that it is done with, `photosDone`, so that a Scan that
  /// continues where the last one stopped starts where that one was. Nil
  /// while no Scan runs, as while a Check runs, which shows no progress, and
  /// while the running one has not yet read the library and so cannot know
  /// how many Photos there are. Where it reads the library again, on the
  /// app's return while it goes on (`open()`), it stays as it was until the
  /// Scan has read the library, and then counts of the library as it is.
  /// Each change shows in the Scan's continued task, where iOS runs one, as
  /// `photosDone` of `photosInLibrary`.
  public private(set) var progress: Double? {
    didSet {
      continuedTaskOfTheScan.show(
        progress == nil ? nil : ScanProgress(photosDone: photosDone, of: photosInLibrary))
    }
  }

  /// The Photo Groups of the library's Photos, newest first by their newest
  /// Photo, grouped from their Analyses, each with its Suggestion, ranked
  /// from its Photos in creation order and their Analyses, and with the
  /// User's Decision that applies to it, or whether it changed since one, of
  /// the Decisions the store keeps and those made since: once the last Scan
  /// was complete, or stopped; or, until a Scan starts, at launch, first
  /// those the store keeps, as they last showed, each with the Decision it
  /// carries until the model has read those the store keeps, and then, once
  /// it has read the library, those grouped from the stored Analyses
  /// (`open()`). None before either. On each return to the foreground, they
  /// are grouped again from the Distances kept, less every Photo that is
  /// gone (`open()`), or, where a Scan runs, as that Scan reads the library
  /// again; and, at launch and on each return, where the last
  /// Scan was complete, once the Check has analyzed the Photos new to the
  /// library and those edited since, from the Analyses that describe the
  /// library's Photos as they are (`open()`). From when a Scan has read the
  /// library until it is complete or has stopped, they are grouped again
  /// from the Distances kept when they were grouped last, among the Photos
  /// that Scan read: less every Photo that is gone or was edited since; or,
  /// where the model has grouped none since launch, as where it resumes a
  /// Scan as the app launches, from the stored Analyses that describe those
  /// Photos as they are. A Scan that stops before it is complete groups the
  /// Photos it has Analyses of, those it found up to date and those it
  /// analyzed, so that they show what it analyzed (`isPartial`), and so does
  /// a Check that stops. Where they are grouped from exactly those Analyses
  /// already, as where a Scan, or a Check, analyzed none of an unchanged
  /// library, they stay as they are. A changed setting groups the Photos
  /// grouped last again from the Distances kept, without a Scan
  /// (`settings`).
  ///
  /// They are `grouped` with the Decisions applied, and only
  /// `applyTheDecisions()` sets them: after each grouping, and after each
  /// change of the Decisions. The store keeps them as they show after each,
  /// for the next launch (`waitUntilTheStoreKeepsWhatItShows()`). Where they
  /// hold a Photo Group to review again, or none at all, the burst of the
  /// Celebration of the last review is no longer due
  /// (`burstOfTheLastReviewIsDue`).
  public private(set) var photoGroups: [PhotoGroup] = [] {
    didSet { if !showsAllPhotoGroupsReviewed { burstOfTheLastReviewIsDue = false } }
  }

  /// The order of the Photo Groups to review (spec 0005, The order in the
  /// Library Model), which the User chooses in the menu "Sort By" of the
  /// Similar Photos tab: Newest, until the model has read the order its store
  /// keeps, at the first opening, before the Photo Groups it keeps show
  /// (`open()`), or the User chooses one. A choice made before the model has
  /// read it takes its place. Each choice the store keeps at once, each after
  /// the one before (`waitUntilTheStoreKeepsWhatItShows()`), beside the
  /// settings and not in them, so that their reset leaves it
  /// (`resetTheSettings()`). An order the store cannot save applies all the
  /// same, as long as the app runs.
  ///
  /// It orders `photoGroupsToReview` and the next to review
  /// (`nextPhotoGroupToReview(after:)`) alone: `photoGroups`, and so the
  /// reviewed ones, what a Deletion deletes and the Photo Groups the store
  /// keeps for the next launch, stay newest first.
  public var photoGroupOrder: PhotoGroupOrder {
    get { appliedOrder }
    set {
      guard newValue != appliedOrder || !hasReadTheStoredOrder else { return }
      appliedOrder = newValue
      hasReadTheStoredOrder = true
      saveTheOrder()
    }
  }

  /// The order of the Photo Groups to review now: `photoGroupOrder`.
  private var appliedOrder = PhotoGroupOrder.newest
  /// Whether the model has read the order the store keeps, or the User chose
  /// one before it did.
  private var hasReadTheStoredOrder = false
  /// The saving of the order, each choice after the one before, so that the
  /// store keeps the last.
  private var savingTheOrder = OneAfterTheOther()

  /// The Photo Groups the User has yet to review, which the Similar Photos
  /// tab lists: of `photoGroups`, those not reviewed, in the order the User
  /// chose (`photoGroupOrder`): under Newest, newest first by their newest
  /// Photo; under Most Photos, those that hold the most Photos first, and of
  /// those that hold as many, newest first.
  public var photoGroupsToReview: [PhotoGroup] {
    photoGroupOrder.ordered(photoGroups.filter { !$0.isReviewed })
  }

  /// The Photo Groups the User reviewed, with Done or Keep All, which the
  /// Reviewed tab lists: of `photoGroups`, those reviewed, in their order,
  /// newest first.
  public var reviewedPhotoGroups: [PhotoGroup] {
    photoGroups.filter(\.isReviewed)
  }

  /// Whether the Similar Photos tab says "All groups reviewed", as the
  /// Celebration of the last review (spec 0006, The Celebrations), with how
  /// many Photo Groups the Reviewed tab lists, at least one: where there are
  /// Photo Groups, and every one of them is reviewed. Where there are none,
  /// it says "No similar photos found" instead, or what it says before the
  /// first Scan. Only a review starts the Celebration, whose burst then
  /// plays once (`burstOfTheLastReviewIsDue`); otherwise it shows still.
  public var showsAllPhotoGroupsReviewed: Bool {
    !photoGroups.isEmpty && photoGroupsToReview.isEmpty
  }

  /// The Photo Group to review that the Similar Photos tab opens after Done
  /// or Keep All on the Photo Group identified: of `photoGroups` in the
  /// order the User chose (`photoGroupOrder`), as the tab lists them, the
  /// first after it that is to review, or else, past the last, the first
  /// before it; nil where no other is to review, and the tab returns to its
  /// list. Where the model has no Photo Group of exactly those Photos, as
  /// where a Scan changed it meanwhile, the first that is to review.
  public func nextPhotoGroupToReview(after photoGroupID: PhotoGroup.ID) -> PhotoGroup? {
    let ordered = photoGroupOrder.ordered(photoGroups)
    let position = ordered.firstIndex { $0.id == photoGroupID }
    let after = position.map { ordered[($0 + 1)...] + ordered[..<$0] } ?? ordered[...]
    return after.first { !$0.isReviewed }
  }

  /// The Photos a Deletion deletes now (spec 0002, Deletion), which the
  /// Delete button counts: of each reviewed Photo Group, every Photo that is
  /// not one of its Keepers, and never a favorite; none of a Photo Group that
  /// would keep none of its Photos, since each keeps at least one; and none
  /// of a Photo Group to review. In the order of `photoGroups`, and of the
  /// Photos of each, newest first. None where no Photo Group is reviewed.
  public var photosToDelete: [Photo] {
    reviewedPhotoGroups.flatMap(\.photosToDelete)
  }

  /// How many Photos of the reviewed Photo Groups stay where a Deletion
  /// deletes `photosToDelete`, as its summary says: their Keepers, and every
  /// Photo of one kept whole, or of one that would keep none.
  public var photosStaying: Int {
    reviewedPhotoGroups.reduce(0) { $0 + $1.photos.count } - photosToDelete.count
  }

  /// The Reclaimable Space of a Deletion of `photosToDelete`, as the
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

  /// What a Deletion waits for before it can start, as the line under the
  /// Delete button says (spec 0002, user story 52).
  public enum DeletionWait: Sendable, Hashable {
    /// The Scan that runs, until it stops.
    case scan
    /// The library check, until it is up to date.
    case libraryCheck
  }

  /// What a Deletion waits for now, and so the Delete button: the Scan that
  /// runs, or else, while none runs, the library check while it is
  /// checking; nil where it waits for neither.
  public var deletionWaitsFor: DeletionWait? {
    if scanState == .running { return .scan }
    if libraryCheck == .checking { return .libraryCheck }
    return nil
  }

  /// Whether `delete()` starts a Deletion, and so whether the Delete button
  /// and the summary's confirm button can be tapped: where there are Photos
  /// to delete, while the Deletion waits for nothing (`deletionWaitsFor`),
  /// and while no Deletion is under way.
  public var canDelete: Bool {
    !photosToDelete.isEmpty && deletionWaitsFor == nil && deletionStep == nil
  }

  /// What a Deletion under way does, as the screen says.
  public enum DeletionStep: Sendable, Hashable {
    /// It reads the library's Photos: right before it asks iOS, and again
    /// once iOS answered, or where nothing was left to ask about.
    case readingTheLibrary
    /// It waits for iOS's answer to its request to delete that many Photos,
    /// since the time given, while iOS asks the User.
    case waitingForIOS(photos: Int, since: Date)
  }

  /// The step of the Deletion under way; nil while none is.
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
  /// returns what the Deletion came to: the one function of the app that
  /// deletes Photos, behind the review and the summary (spec 0002, Further
  /// Notes). Where `canDelete` is false, it does nothing, and returns nil.
  ///
  /// Right before it asks iOS, it reads the library's Photos again, those of
  /// the reviewed Photo Groups it deletes from, and leaves out each of them
  /// one of whose Photos is gone, was modified since the User reviewed it,
  /// or became a favorite while it would be deleted
  /// (`PhotoGroup.hasChanged(asTheLibraryHolds:)`): that Photo Group comes
  /// back for review, with the app's Suggestion, as its Decision is deleted,
  /// in the store too. Where nothing is left to delete, it asks iOS nothing.
  ///
  /// It asks iOS once for all the Photos left, and then:
  ///
  /// - **Deleted**: the Photo Groups it deleted from are gone, with their
  ///   Decisions, and the Analyses of the deleted Photos, also in the store.
  ///   The Keepers left of one, where they still form a Photo Group, form a
  ///   new one, to review, with the app's Suggestion.
  /// - **Declined**: nothing changes, and the reviews are kept.
  /// - **Failed**: it changes nothing itself; iOS's reason is in the result.
  ///
  /// Then it checks the library, as `open()` does, which changes nothing in
  /// it, unless the Deletion surely changed nothing
  /// (`DeletionResult.changedNothing`): after iOS deleted, or failed, and
  /// where a Photo Group came back for review, so that this holds its
  /// Photos as the library holds them now, and the User reviews it as it is.
  /// Where the last Scan was complete, the Check follows, as at an opening,
  /// which analyzes the Photos new and edited since, and deletes the
  /// Analyses of those that are gone.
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
    await forgetTheDecisions(of: changed)
    let toDelete = unchanged.flatMap(\.photosToDelete)
    var answer: DeletionAnswer?
    if !toDelete.isEmpty {
      deletionStep = .waitingForIOS(photos: toDelete.count, since: .now)
      answer = await library.delete(Set(toDelete.map(\.id)))
      deletionStep = .readingTheLibrary
    }
    if answer == .deleted {
      await forget(unchanged, deleted: toDelete)
    }
    let result = DeletionResult(
      answer: answer, photosDeleted: answer == .deleted ? toDelete.count : 0,
      photoGroupsSentBackForReview: changed.map(\.id))
    if !result.changedNothing {
      await checkTheLibrary()
    }
    return result
  }

  /// Forgets the Photo Groups given, once iOS deleted the Photos given of
  /// them: they no longer show, and their Decisions and the deleted Photos'
  /// Analyses are deleted.
  private func forget(_ deletedFrom: [PhotoGroup], deleted: [Photo]) async {
    await forgetTheDecisions(of: deletedFrom)
    let deletedFromIDs = Set(deletedFrom.map(\.id))
    grouped.removeAll { deletedFromIDs.contains($0.id) }
    await delete(analysesOf: Set(deleted.map(\.id)))
  }

  /// Deletes the Decisions on exactly the Photos of the Photo Groups given,
  /// in memory and in the store, after every change of the stored Decisions
  /// made before: those of the Photo Groups a Deletion deleted from, or sent
  /// back for review, which then show their Suggestions.
  private func forgetTheDecisions(of photoGroups: [PhotoGroup]) async {
    guard !photoGroups.isEmpty else { return }
    let photoIDs = photoGroups.map { Set($0.id) }
    var decisions = decisions
    for photos in photoIDs {
      decisions.remove(on: photos)
    }
    self.decisions = decisions
    await changeTheStoredDecisions { try await $0.deleteDecisions(on: photoIDs) }
  }

  /// The Photo Groups as the model last grouped them, without the User's
  /// Decisions, or, at launch, as the store keeps them, with the Decisions
  /// they carry: each grouping sets them, and so publishes `photoGroups`.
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
  private var savingSettings = OneAfterTheOther()
  /// The Photo Groups published last that are yet to be saved, where they
  /// wait for the saving of those published before.
  private var photoGroupsToSave: [PhotoGroup]?
  /// The saving of the Photo Groups published, while it is under way.
  private var savingPhotoGroups: Task<Void, Never>?

  /// Whether the Photo Groups are of only some of the library's Photos: those
  /// of a Scan that stopped, cancelled or paused, before it was done with
  /// every Photo. Each tab marks those it lists as partial, with how many
  /// Photos were analyzed out of how many.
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
  /// only under Access that lets a Scan read the library
  /// (`showsTheLastCompleteScan`); and only while the Photo Groups leave out
  /// no Photo the library holds of those that Scan analyzed, which they do
  /// where its Analyses carry another version
  /// (`leavesOutPhotosOfAnotherVersion`).
  public var showsNoSimilarPhotosFound: Bool {
    showsTheLastCompleteScan && photoGroups.isEmpty && libraryCheck == .upToDate
      && !leavesOutPhotosOfAnotherVersion
  }

  /// Whether the Photo Groups leave out Photos the library holds whose
  /// Analyses the store keeps carry another version than the model analyzes
  /// with, as after an update that raised `Analysis.currentVersion`: the
  /// Distances of those to the others cannot be measured, so the library
  /// check at launch leaves them out, and so does the Check, which analyzes
  /// only those edited since, until a complete Scan has analyzed them again.
  private var leavesOutPhotosOfAnotherVersion = false

  /// Whether the screen says "Checking for changes…": while the library
  /// check is checking, and no Scan runs, whose status shows in its place.
  public var showsCheckingForChanges: Bool {
    libraryCheck == .checking && scanState != .running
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
  /// has not yet been asked, but not while they are, and while no Deletion
  /// is under way. The library check does not hold it back (spec 0002, story
  /// 19): of what the User does, only Delete is to wait for that (story 52).
  public var canStartScan: Bool {
    scanState != .running && scanState != .paused && !isAskingForAccess && !isWithoutAccess
      && deletionStep == nil
  }

  private let library: any PhotoLibrary
  private let analyzer: any PhotoAnalyzer
  private let store: any LibraryModelStore
  private let analysisVersion: Int
  /// The continued task of the running Scan, where the User started it with
  /// a tap. While iOS runs it, leaving the foreground does not pause the
  /// Scan (`leaveTheForeground()`).
  private let continuedTaskOfTheScan: ContinuedTaskOfTheScan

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
  private var savingDecisions = OneAfterTheOther()

  /// A model of the library, which analyzes with the analyzer and keeps the
  /// Analyses, the User's Decisions and the settings in the store. Its
  /// Analyses carry `analysisVersion`, and a Scan analyzes again each Photo
  /// whose Analysis carries another, as the app does once
  /// `Analysis.currentVersion` is raised. A Scan that the User starts with a
  /// tap it submits to `continuedTaskScheduler` as a continued task; without
  /// one, it runs each as one whose task iOS refused.
  public init(
    library: any PhotoLibrary, analyzer: any PhotoAnalyzer, store: any LibraryModelStore,
    analysisVersion: Int = Analysis.currentVersion,
    continuedTaskScheduler: (any ContinuedTaskScheduler)? = nil
  ) {
    self.library = library
    self.analyzer = analyzer
    self.store = store
    self.analysisVersion = analysisVersion
    continuedTaskOfTheScan = ContinuedTaskOfTheScan(scheduler: continuedTaskScheduler)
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
  /// The run of the Scan under way in `scanTask`, or the last one: its
  /// first, or the one that reads the library again on the app's return
  /// while the Scan goes on (`readTheLibraryAgainInTheScan()`).
  private var scanRun: Task<Bool, Never>?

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
  /// that describe no Photo of the library as it is: it tries again the
  /// Photos that the last Scan, and each Check since, could not analyze, and
  /// once complete, leaves to the next those it could not analyze. It
  /// analyzes those Photos up to `analysesAtOnce` at a time and off the main
  /// actor, publishing its counts and progress as each Photo completes, and
  /// saves the Analyses in batches of `batchSize`, and the rest when it
  /// stops. A Photo that fails does not stop it. Once it has analyzed every
  /// Photo it could, it groups the Photos into Photo Groups from their
  /// Analyses, off the main actor, and only then is complete. A Scan that
  /// stops before groups the Photos it has Analyses of all the same.
  ///
  /// The store keeps the last Scan's outcome (`lastScanOutcome`): unfinished
  /// from its start, then complete, cancelled by the User, or unfinished
  /// where it paused. Once it has read the library, the library check is up
  /// to date.
  ///
  /// A Check under way stops, as leaving the foreground stops it, and the
  /// Scan reads the store once it has saved what it analyzed.
  ///
  /// The Scan is the User's tap (spec 0002, The Scan in the background): as
  /// it starts, it is submitted as a continued task, which shows its
  /// progress once it has read the library, as each Photo is done, so that
  /// it goes on as the app leaves the foreground while iOS runs the task
  /// (`leaveTheForeground()`). Where iOS refuses the task, the Scan runs as
  /// before, and pauses as the app leaves. Where iOS ends it while the app is
  /// away, the Scan pauses, and resumes as the app opens; in the foreground,
  /// it goes on, and pauses once the app leaves. On the app's return while
  /// the Scan goes on, it reads the library again, in the same task, so that
  /// it drops the Photos the User deleted meanwhile (`open()`). The model
  /// ends the task once the Scan has stopped and the store keeps what the
  /// screen shows: complete, or not, where the User cancelled the Scan or it
  /// paused.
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

  /// Pauses the running Scan, as leaving the foreground does where iOS runs
  /// no continued task of it (`leaveTheForeground()`): it stops as `cancel()`
  /// stops it, but its state is paused, so that `resume()` starts it again.
  /// Without a running Scan, it does nothing.
  public func pause() {
    stop(as: .paused)
  }

  /// Leaves the foreground, as the app does each time it goes to the
  /// background: it pauses the running Scan, as `pause()` does, and the next
  /// `open()` checks the library again, as the app's return opens the model.
  /// A Scan whose continued task iOS runs goes on instead, until iOS ends the
  /// task while the app is away, which pauses it then (`scan()`), and the
  /// next `open()` has it read the library again.
  ///
  /// It stops the library check under way too, and so the Check it runs,
  /// which stops as a Scan stops, after saving what it analyzed: the library
  /// check stays checking, and the next `open()` checks the library again,
  /// so that its Check continues where this one stopped.
  public func leaveTheForeground() {
    hasLeftTheForeground = true
    if !continuedTaskOfTheScan.runs { pause() }
    libraryChecks.last?.cancel()
  }

  /// Resumes a paused Scan, as opening the model does on the app's return to
  /// the foreground (`open()`): it runs a Scan, which continues where the
  /// paused one stopped, and returns once that has stopped. No tap started
  /// it, so it has no continued task, and pauses as the app leaves. Without
  /// a paused Scan, it does nothing.
  ///
  /// It first reads the Access again, as `refreshAccess()` does, since the
  /// User may have changed it in Settings while the app was away. Where that
  /// lets a Scan read nothing, the Scan stays paused, until a later return
  /// finds the Access back.
  public func resume() async {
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
  /// check is up to date, or has stopped, as where the app left the
  /// foreground meanwhile.
  ///
  /// At launch, it first publishes the Photo Groups the store keeps, in the
  /// order the store keeps (`photoGroupOrder`), before it reads anything
  /// else: as they showed last, with the User's Keepers, and whether each
  /// changed since a Decision. Then it publishes the last Scan's outcome. A
  /// store of a version without them gives no Photo Group, Newest, and a Scan
  /// outcome of none yet.
  ///
  /// Then, and on each return, it reads the Access again, as
  /// `refreshAccess()` does, and checks the library: while it checks, the
  /// Photo Groups can be opened and changed. It reads the library's Photos
  /// and drops those that are gone from the Photo Groups, without analyzing
  /// anything, so that a Photo Group left with one Photo is gone: it groups
  /// the Photos grouped last again from the Distances kept, or, where it has
  /// kept none since launch, the library's Photos from the Analyses the store
  /// keeps of the version it analyzes with. A Photo edited since its
  /// Analysis, or marked a favorite, stays, as the library holds it, with its
  /// Analysis as it was, until a Scan, or the Check, analyzes it again.
  /// Where the Access lets a Scan read nothing, or the User has not yet been
  /// asked, it reads the settings alone, and asks nothing. Where a Scan
  /// groups the Photos before it ends, it publishes nothing: the Scan read
  /// the library itself.
  ///
  /// Where the last Scan was complete, the Check follows (spec 0002, The
  /// Scan in the background), of the Photos the library check read: it
  /// analyzes the Photos new to the library, and those edited since their
  /// Analyses, as a Scan analyzes them, and then groups the Photos again,
  /// and the library check is checking until it is done. An unchanged
  /// library it analyzes nothing of: it leaves to the next Scan the Photos
  /// that the last Scan, or a Check since, could not analyze, unless they
  /// were edited since, and those whose Analyses carry another version
  /// alone (`leavesOutPhotosOfAnotherVersion`). It shows only as the library
  /// check checking: the Scan's state, its progress and its Scan outcome
  /// stay as they are, and it keeps no screen awake. Leaving the foreground
  /// stops it (`leaveTheForeground()`), and the next opening continues it.
  /// After a Scan the User cancelled, and before the first, nothing is
  /// analyzed.
  ///
  /// Each opening checks the library after the one before it, and the
  /// library check is checking until the last of them is done. Where two
  /// come at once, the second reads the library once the first has.
  ///
  /// A paused Scan it resumes in place of the library check, as `resume()`
  /// does, and returns once that has stopped; and so it does at launch with
  /// a Scan the store keeps unfinished, which a pause stopped before iOS
  /// terminated the app, or which ran as the app ended, under Access that
  /// lets a Scan read the library. Neither has a continued task (`resume()`).
  /// On a return while a Scan runs, as one that went on in its continued
  /// task while the app was away, the Scan reads the library again in place
  /// of the library check, and so drops the Photos that are gone, and it
  /// returns once that Scan has stopped (`readTheLibraryAgainInTheScan()`).
  /// At launch, a Scan that runs, as one the User tapped before the model
  /// opened, read the library itself, and it checks nothing.
  ///
  /// Only the first opening and the first after each `leaveTheForeground()`
  /// open the model; any other returns at once, so that the app can open it
  /// each time its scene turns active: at launch, beside the launch's own
  /// opening, and where it never left the foreground, as once the User
  /// answered iOS's alert for Access.
  public func open() async {
    guard readingTheStore == nil || hasLeftTheForeground else { return }
    let isAReturn = hasLeftTheForeground
    hasLeftTheForeground = false
    let reading = readingTheStore ?? Task { await publishWhatTheStoreKeeps() }
    readingTheStore = reading
    await reading.value
    refreshAccess()
    switch scanState {
    case .running where isAReturn: await readTheLibraryAgainInTheScan()
    // As where the User tapped Scan before the launch opened the model.
    case .running: return
    case .paused: await resume()
    // The store keeps a Scan unfinished that a pause stopped before iOS
    // terminated the app, or that ran as the app ended.
    case .idle where lastScanOutcome == .unfinished && access.letsAScanRead: await start()
    case .idle, .cancelled, .complete: await checkTheLibrary()
    }
  }

  /// Publishes what the store keeps for the launch, as the app does at
  /// launch: first the order, so that the Photo Groups show in it at once,
  /// then the Photo Groups as they showed, before it reads anything else, and
  /// then the last Scan's outcome; no Photo Group where the Access lets a
  /// Scan read nothing. Where a Scan started since, it publishes no Photo
  /// Group and no outcome: that Scan has its own outcome, and reads the
  /// library itself.
  private func publishWhatTheStoreKeeps() async {
    await readTheStoredOrder()
    if access.letsAScanRead, let stored = try? await store.photoGroups() {
      guard scanState == .idle else { return }
      grouped = stored
    }
    let outcome = try? await store.scanOutcome()
    guard scanState == .idle, let outcome else { return }
    lastScanOutcome = outcome
  }

  /// Checks the library, after any library check under way, which read it
  /// before the app last opened: until then, the library check is checking.
  /// Where the last Scan was complete, the Check follows, of the Photos it
  /// read, unless a Scan started since the app opened, which reads the
  /// library itself. A library check that leaving the foreground, or a Scan
  /// that starts, stopped is not done: the library check stays checking.
  private func checkTheLibrary() async {
    libraryCheck = .checking
    let scanAtOpening = scanTask
    let thisLibraryCheck = libraryChecks.then {
      // Nothing where it stopped before it started, as where the app left
      // the foreground meanwhile.
      guard !Task.isCancelled, let photos = await self.dropThePhotosThatAreGone() else { return }
      // A Scan that started since reads the library itself.
      guard self.lastScanOutcome == .complete, self.scanTask == scanAtOpening, !Task.isCancelled
      else { return }
      self.isRunningACheck = true
      await self.check(photos)
      self.isRunningACheck = false
    }
    await thisLibraryCheck.value
    // A later library check has its own end, and one that stopped is not
    // done.
    guard libraryChecks.last == thisLibraryCheck, !thisLibraryCheck.isCancelled else { return }
    libraryCheck = .upToDate
  }

  /// Reads the library's Photos, and groups them again without those that
  /// are gone, as `open()` checks the library: every other Photo takes part
  /// as the library holds it now, with its Analysis as it was, even where it
  /// was edited since, until a Scan, or the Check, analyzes it again. Where
  /// the model has grouped none since launch, it groups them from the
  /// Analyses the store keeps of the version it analyzes with; the Photos of
  /// the others it leaves out (`leavesOutPhotosOfAnotherVersion`). It
  /// returns the Photos it read, for the Check; none where the Access lets a
  /// Scan read nothing.
  private func dropThePhotosThatAreGone() async -> [Photo]? {
    await readTheStoredSettings()
    guard access.letsAScanRead else { return nil }
    let kept = groupingsKept
    let photos = await library.photos()
    await readTheStoredDecisions()
    guard kept > 0 else {
      let stored = await storedAnalyses()
      let ofThisVersion = photos.compactMap { stored[$0.id] }.filter {
        $0.version == analysisVersion
      }
      // Set before the Photo Groups show, as with them: a Scan that groups
      // the Photos first is complete only once it analyzed them again.
      leavesOutPhotosOfAnotherVersion =
        ofThisVersion.count < photos.count { stored[$0.id] != nil }
      await publishPhotoGroups(of: photos, from: ofThisVersion, unless: { groupingsKept != kept })
      return photos
    }
    let stillThere = lastGrouping.amongThoseStillThere(photos)
    let settings = settings
    let regrouped = await stillThere.grouped(with: settings)
    guard groupingsKept == kept else { return photos }
    publish(regrouped, of: stillThere, groupedWith: settings)
    return photos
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
  /// A toggle that changes the mark is the model's `lastKeepMarkToggle` as
  /// the Decision applies. A favorite's mark stays, and so does that of the
  /// Photo Group's last Keeper: it returns why, changes nothing, and saves
  /// nothing. Where the model has no Photo Group of exactly those Photos, or
  /// the Photo is none of them, it does nothing.
  @discardableResult
  public func toggleKeeper(_ photoID: Photo.ID, in photoGroupID: PhotoGroup.ID) async
    -> KeeperMarkRefusal?
  {
    guard let toggled = photoGroup(photoGroupID)?.decisionToggling(photoID) else { return nil }
    switch toggled {
    case .failure(let refusal):
      return refusal
    case .success(let decision):
      lastKeepMarkToggle = KeepMarkToggle(
        photo: photoID, count: (lastKeepMarkToggle?.count ?? 0) + 1)
      await apply(decision)
      return nil
    }
  }

  /// The last toggle of Keep that changed a Keep mark (`toggleKeeper(_:in:)`),
  /// with the Photo whose mark it changed; nil before the first. It changes
  /// with the mark, in the same update of the screens, and the app pops that
  /// Photo's mark, with a haptic, each time it does (spec 0006, The Keep
  /// mark): so a toggle the model refuses, for a favorite or the last
  /// Keeper, gives neither. Done, Keep All, a Scan, a Check, a library check
  /// and a Deletion leave it as it is, though they may change marks.
  public private(set) var lastKeepMarkToggle: KeepMarkToggle?

  /// Confirms the Photo Group's Keepers, as the User does with Done on its
  /// screen, or with Done on its row of the Similar Photos tab, by a swipe to
  /// the left (spec 0005, The swipe): it saves them as a reviewed Decision on exactly its Photos, also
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
  /// its screen, or on its row of the Similar Photos tab, by a swipe to the
  /// right: it saves a reviewed Decision on exactly its Photos, whose
  /// Keepers are all of them, and returns as `confirm(_:)` does. Where the
  /// model has no Photo Group of exactly those Photos, it does nothing.
  public func keepAll(_ photoGroupID: PhotoGroup.ID) async {
    await review(photoGroupID, with: \.decisionKeepingAll)
  }

  /// How many reviews the model has made since it was made: each Done and
  /// Keep All, on a Photo Group's screen or by a swipe on its row, that
  /// reviewed a Photo Group the model holds, one reviewed already too, as
  /// the Decision applies (`confirm(_:)`, `keepAll(_:)`). The app gives a
  /// success haptic each time it grows (spec 0006, Reviewing), so that a
  /// review the model does not make gives none. A toggle of Keep, a Scan, a
  /// Check, a library check and a Deletion leave it as it is.
  public private(set) var reviewsMade = 0

  /// Whether the burst of the Celebration of the last review (spec 0006, The
  /// Celebrations) is yet to play, so that it plays once, right after the
  /// review that started the Celebration, and shows still at launch and on a
  /// later visit to the Similar Photos tab.
  ///
  /// Each Done and Keep All, on a Photo Group's screen or by a swipe on its
  /// row, that reviews the last Photo Group to review, so that the tab says
  /// "All groups reviewed" (`showsAllPhotoGroupsReviewed`), starts the
  /// Celebration, and makes the burst due. Nothing else does: a launch on a
  /// store whose Photo Groups are all reviewed, a Scan, a library check, a
  /// Check or a Deletion that leaves none to review, nor a review that
  /// leaves one to review, or that reviews again a Photo Group reviewed
  /// already, as where none was left to review before it.
  ///
  /// It is due until the tab plays it (`markTheBurstOfTheLastReviewPlayed()`):
  /// at once after a swipe on the last row to review, and after Done or Keep
  /// All on the last Photo Group's screen as the tab returns to its list. The
  /// User going to the other tab before then ends it (`leaveTheTab()`), as
  /// where that screen was opened from the Reviewed tab, whose review the
  /// Similar Photos tab shows on a later visit; and so does a Photo Group to
  /// review that comes back first, as where the User toggles Keep in the one
  /// just reviewed, since the chore is not done any more.
  public private(set) var burstOfTheLastReviewIsDue = false

  /// Marks the burst of the Celebration of the last review as played, as
  /// the Similar Photos tab plays it, or shows it still under Reduce Motion:
  /// it is no longer due (`burstOfTheLastReviewIsDue`).
  public func markTheBurstOfTheLastReviewPlayed() {
    burstOfTheLastReviewIsDue = false
  }

  /// Leaves the tab shown for the other, as the User does with a tap in the
  /// tab bar, or on "Go to Reviewed": the burst of the Celebration of the
  /// last review that has yet to play no longer does
  /// (`burstOfTheLastReviewIsDue`), since the Similar Photos tab shows next
  /// on a later visit.
  public func leaveTheTab() {
    burstOfTheLastReviewIsDue = false
  }

  /// Applies and saves the reviewed Decision that the Photo Group identified
  /// makes, as `confirm(_:)` and `keepAll(_:)` do, and counts the review
  /// (`reviewsMade`), and, where it reviews the last Photo Group to review,
  /// makes the burst of the Celebration it starts due
  /// (`burstOfTheLastReviewIsDue`), as the Decision applies; where the model
  /// has no Photo Group of exactly those Photos, it does nothing.
  private func review(
    _ photoGroupID: PhotoGroup.ID, with reviewedDecision: (PhotoGroup) -> Decision
  ) async {
    guard let photoGroup = photoGroup(photoGroupID) else { return }
    reviewsMade += 1
    // The reviewed Decision on exactly its Photos makes it reviewed, and so
    // leaves none to review, at once, before the store saves it.
    if photoGroupsToReview.map(\.id) == [photoGroupID] { burstOfTheLastReviewIsDue = true }
    await apply(reviewedDecision(photoGroup))
  }

  /// Of `photoGroups`, the Photo Group of exactly the Photos identified; nil
  /// where the model has none.
  private func photoGroup(_ photoGroupID: PhotoGroup.ID) -> PhotoGroup? {
    photoGroups.first { $0.id == photoGroupID }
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
      let (regrouping, savingSettings) = (regrouping, savingSettings.last)
      await regrouping?.value
      await savingSettings?.value
      // A change made meanwhile has its own.
      if regrouping == self.regrouping && savingSettings == self.savingSettings.last { return }
    }
  }

  /// Returns once the store has saved what the start screen shows at the
  /// next launch, before anything else is read, or could not: the order the
  /// User chose last, the Photo Groups as they show, as it saves them each
  /// time they change, and the last Scan's outcome; and the Photos not
  /// analyzed that the Check at the next launch leaves to the next Scan. The
  /// app waits with it in the background, where iOS would otherwise suspend
  /// it before the store has saved them.
  public func waitUntilTheStoreKeepsWhatItShows() async {
    await savingTheOrder.last?.value
    while let saving = savingPhotoGroups {
      await saving.value
    }
    await savingTheLastScan.last?.value
  }

  /// Returns once the running Scan, or the last one, has stopped, as
  /// `scan()` does: a paused or cancelled one once its analyses under way
  /// have ended, after saving what it analyzed and grouping the Photos it
  /// has Analyses of. Without a Scan, it returns at once. The app waits with
  /// it in the background, where iOS would otherwise suspend it before a
  /// paused Scan has saved, and where a Scan goes on in its continued task
  /// until it stops.
  public func waitUntilTheScanStops() async {
    _ = await scanTask?.value
  }

  /// Returns once the last library check has stopped, or is done: one that
  /// leaving the foreground stopped once it has read the library, and its
  /// Check, where it runs one, once its analyses under way have ended, after
  /// saving what it analyzed and grouping the Photos it has Analyses of.
  /// Without a library check, it returns at once. The app waits with it in
  /// the background, where iOS would otherwise suspend it before a paused
  /// Check has saved.
  public func waitUntilTheLibraryCheckStops() async {
    await libraryChecks.last?.value
  }

  /// Runs the Scan of `scan()` and `resume()`, and of `open()` where it
  /// resumes one: `tapped` where the User started it with a tap, so that it
  /// goes on in the background where iOS runs its continued task.
  private func start(tapped: Bool = false) async {
    scanState = .running
    // Until it ends otherwise, as where the app ends while it runs.
    keep(.unfinished)
    let stopped = scanTask
    // A Check under way stops, as leaving the foreground stops it: this Scan
    // takes its place. It runs in the last library check, as every one
    // before has stopped.
    let check = isRunningACheck ? libraryChecks.last : nil
    check?.cancel()
    let task = Task {
      // A stopped Scan, or Check, saves what it analyzed before this one
      // reads the store.
      _ = await stopped?.value
      await check?.value
      return await runAgainOnEachReturn()
    }
    scanTask = task
    if tapped {
      // Where iOS ends the task while the app is away, the Scan pauses, as
      // one without a task does when the app leaves, and counts as
      // unfinished; in the foreground, it goes on, and pauses once the app
      // leaves.
      continuedTaskOfTheScan.submit(
        for: task, whenIOSEndsIt: { if self.hasLeftTheForeground { self.pause() } },
        untilSaved: { await self.waitUntilTheStoreKeepsWhatItShows() })
    }
    _ = await task.value
  }

  private func stop(as state: ScanState) {
    guard scanState == .running else { return }
    scanState = state
    keep(state == .cancelled ? .cancelledByTheUser : .unfinished)
    progress = nil
    scanTask?.cancel()
  }

  /// Takes the Scan outcome as the last Scan's, and saves it, after those
  /// taken before, so that the store keeps the last.
  private func keep(_ outcome: ScanOutcome) {
    lastScanOutcome = outcome
    let store = store
    // A Scan outcome that cannot be saved still shows, until the app ends.
    savingTheLastScan.then { try? await store.save(outcome) }
  }

  /// Runs the Scan of `start(tapped:)` in its task, `run()`, and again each
  /// time the app's return stops that run while the Scan goes on
  /// (`readTheLibraryAgainInTheScan()`), so that the Scan reads the library
  /// as it is then; and returns whether the Scan is complete, once a run is
  /// complete or the Scan has stopped. A stop of the Scan, which cancels its
  /// task, stops the run under way too.
  private func runAgainOnEachReturn() async -> Bool {
    while true {
      let thisRun = Task { await run() }
      scanRun = thisRun
      let complete = await withTaskCancellationHandler {
        await thisRun.value
      } onCancel: {
        thisRun.cancel()
      }
      // Where the app's return stopped the run alone, the Scan goes on and
      // runs again; a stop of the Scan stopped the run with it.
      guard !complete, thisRun.isCancelled, !Task.isCancelled else { return complete }
    }
  }

  /// Has the running Scan read the library again, as the app's return does
  /// in place of the library check where the Scan went on in its continued
  /// task while the app was away (`open()`): the library check is checking,
  /// and the Scan's run stops, as a pause stops a Scan, after saving what it
  /// analyzed and grouping the Photos it has Analyses of; and then the Scan,
  /// still running, in the same continued task, runs again, as a resumed
  /// Scan does. So it drops the Photos that are gone from the Photo Groups,
  /// and forgets their Analyses, analyzes those new to the library, and
  /// counts its progress of the library as it is; and the library check is
  /// up to date once it has read the library. It returns once the Scan has
  /// stopped. Where the User cancelled the Scan before it read the library
  /// again, while its run still waited for the analyses under way, the
  /// library check reads it then, as an opening does after any Scan the User
  /// cancelled.
  ///
  /// Where the Access lets a Scan read nothing, as where the User turned it
  /// off in Settings meanwhile, the Scan pauses instead, and reads nothing,
  /// so that it forgets no Analysis; a later return that finds the Access
  /// back resumes it, as it resumes any paused Scan (`resume()`).
  private func readTheLibraryAgainInTheScan() async {
    guard access.letsAScanRead else {
      pause()
      _ = await scanTask?.value
      return
    }
    libraryCheck = .checking
    // A Scan whose task waits to run reads the library itself.
    scanRun?.cancel()
    _ = await scanTask?.value
    // A Scan that paused meanwhile reads it as the next opening resumes it,
    // and one that started since reads it itself.
    if libraryCheck == .checking, scanState == .cancelled { await checkTheLibrary() }
  }

  /// A run of the Scan of `scan()`, in its task, which a stop of the Scan
  /// cancels, and so does the app's return while the Scan goes on, which
  /// then runs again (`runAgainOnEachReturn()`). Once
  /// cancelled, it changes no state of the model but its Photos, its counts
  /// and its Photo Groups as what it read from the library and the store
  /// gives them, where it stopped before it published them, the counts of the
  /// analyses under way that end all the same, and the Photo Groups it groups
  /// once it has stopped.
  ///
  /// Once complete, it leaves the Photos it could not analyze to the next
  /// Scan, in place of those left before, which it tried again.
  ///
  /// It returns whether it is complete, so that the continued task of a Scan
  /// ends as complete or not: false where it stopped before.
  private func run() async -> Bool {
    await readTheStoredSettings()
    let photos = await library.photos()
    let found = await reconcile(photos, analyzing: .everyOneWithoutAnUpToDateAnalysis)
    let upToDate = found.upToDate
    // Until this Scan is complete or has stopped, the Photo Groups grouped
    // last show, less every Photo that is gone, so that none shows a Photo
    // that is gone (spec 0001, user story 15), and less every Photo edited
    // since, whose kept Distances are not those of its feature print as it is
    // (spec 0002, Grouping): grouped again from the kept Distances, among the
    // Photos this Scan read. Where the model has grouped none since launch,
    // as where the app resumes a Scan as it launches, they are grouped from
    // the stored Analyses that describe the Photos as they are.
    let amongThem =
      groupingsKept == 0
      ? LastGrouping(await Grouping.keptDistances(of: upToDate), of: photos, from: upToDate)
      : lastGrouping.among(photos)
    let settings = settings
    let regrouped = await amongThem.grouped(with: settings)
    await readTheStoredDecisions()
    // Published even by a Scan that stopped while it read or grouped: they
    // are what the library and the store hold. Published together, so that
    // no Photo Group shows a Photo that the counts no longer hold.
    takeThePhotosRead(photos, as: found)
    publish(regrouped, of: amongThem, groupedWith: settings)
    // They hold no Photo that is gone, as a library check would leave them.
    libraryCheck = .upToDate
    guard !Task.isCancelled else {
      await publishPhotoGroups(unlessShown: photos, from: upToDate)
      return false
    }
    progress = share(photosDone, of: photosInLibrary)
    // Deleted before the Scan saves any Analysis, so that none it saves is
    // deleted.
    await delete(analysesOf: found.outdated)
    let analyzed = await analyze(found.toAnalyze, showingProgress: true)
    // Grouped even once the Scan has stopped, before or while it groups, so
    // that the Photo Groups show the Photos it has Analyses of.
    await publishPhotoGroups(unlessShown: photos, from: upToDate + analyzed.made)
    guard !Task.isCancelled else { return false }
    progress = nil
    scanState = .complete
    // It analyzed again every Photo whose Analysis carried another version.
    leavesOutPhotosOfAnotherVersion = false
    // Before its Scan outcome, so that the store never keeps a complete Scan
    // with the Photos an earlier one left.
    leaveToTheNextScan(analyzed.notAnalyzed)
    keep(.complete)
    return true
  }

  /// The Check of `open()`, in the library check's task, of the Photos the
  /// library check read, which leaving the foreground, or a Scan that starts,
  /// cancels. It analyzes the Photos new to the library and those edited
  /// since their Analyses, as a Scan analyzes them, and deletes the Analyses
  /// of the Photos that are gone, and of those it analyzes; and then it
  /// groups the Photos from their Analyses, even once it has stopped, so
  /// that the Photo Groups show what it analyzed, unless they are grouped
  /// from exactly those Analyses already
  /// (`publishPhotoGroups(unlessShown:from:)`). Until then, the Photo Groups
  /// show as the library check grouped them. It leaves to the next Scan the Photos that the last Scan,
  /// or a Check since, could not analyze, as long as they are as they were
  /// then, and adds those it could not analyze; and so are those whose
  /// Analyses carry another version alone, whose Analyses it keeps. It
  /// counts the Photos as it finds them, but changes neither the Scan's
  /// state, nor its progress, nor its Scan outcome, nor the library check,
  /// which the library check sets once the Check is done.
  private func check(_ photos: [Photo]) async {
    let notAnalyzedBefore = await thePhotosNotAnalyzed()
    let found = await reconcile(photos, analyzing: .newAndEdited(notAnalyzedBefore))
    takeThePhotosRead(photos, as: found)
    guard !Task.isCancelled else { return }
    await delete(analysesOf: found.outdated)
    let analyzed = await analyze(found.toAnalyze, showingProgress: false)
    let left = found.notAnalyzedBefore.merging(analyzed.notAnalyzed) { $1 }
    // Less those that are gone, or were analyzed since they were edited.
    if left != notAnalyzedBefore { leaveToTheNextScan(left) }
    // Also where it analyzed nothing: the Photo Groups the library check
    // grouped leave out the Photos of another version too.
    leavesOutPhotosOfAnotherVersion = found.leavesOutPhotosOfAnotherVersion
    await publishPhotoGroups(unlessShown: photos, from: found.upToDate + analyzed.made)
  }

  /// Which of the Photos it read a Scan, or a Check, analyzes
  /// (`reconcile(_:analyzing:)`).
  private enum PhotosToAnalyze {
    /// Every Photo without an Analysis of the Photo as it is, as a Scan
    /// analyzes them: those that could not be analyzed before too, and those
    /// whose Analyses carry another version.
    case everyOneWithoutAnUpToDateAnalysis
    /// The Photos new to the library, and those edited since their Analyses,
    /// of whatever version, as a Check analyzes them. It leaves to the next
    /// Scan the Photos given, which could not be analyzed before, as long as
    /// they are as they were then, by their modification dates, and those
    /// whose Analyses carry another version alone.
    case newAndEdited(_ notAnalyzedBefore: [Photo.ID: Date])
  }

  /// What a Scan, or a Check, makes of the Photos it read and the Analyses
  /// the store keeps of them (`reconcile(_:analyzing:)`).
  private struct Reconciliation {
    /// The Analyses that describe the Photos as they are, in the Photos'
    /// order: of each Photo since its last edit, and of the version the
    /// model analyzes with.
    let upToDate: [Analysis]
    /// The Photos to analyze, in their order.
    let toAnalyze: [Photo]
    /// The Photos that a Check leaves to the next Scan since they could not
    /// be analyzed before, with their modification dates; none for a Scan,
    /// which tries them again.
    let notAnalyzedBefore: [Photo.ID: Date]
    /// Whether a Check leaves to the next Scan Photos whose Analyses carry
    /// another version alone, which grouping leaves out; never a Scan.
    let leavesOutPhotosOfAnotherVersion: Bool
    /// The Photos whose Analyses are to be deleted: those that are gone, and
    /// those to analyze, so that one that fails keeps none of how it looked
    /// before.
    let outdated: Set<Photo.ID>
  }

  /// Reconciles the Photos a Scan, or a Check, read from the library with
  /// the Analyses the store keeps, and decides which of them it analyzes:
  /// the one place that decides it. Without the store's Analyses, every
  /// Photo is analyzed again.
  private func reconcile(_ photos: [Photo], analyzing which: PhotosToAnalyze) async
    -> Reconciliation
  {
    let stored = await storedAnalyses()
    let upToDate = analyses(describing: photos, in: stored)
    let described = Set(upToDate.map(\.photoID))
    let notUpToDate = photos.filter { !described.contains($0.id) }
    let toAnalyze: [Photo]
    let notAnalyzedBefore: [Photo.ID: Date]
    switch which {
    case .everyOneWithoutAnUpToDateAnalysis:
      toAnalyze = notUpToDate
      notAnalyzedBefore = [:]
    case .newAndEdited(let notAnalyzed):
      toAnalyze = notUpToDate.filter { photo in
        // Edited since its Analysis; else it carries another version alone.
        guard let analysis = stored[photo.id] else {
          // New to the library, or edited since it could not be analyzed.
          return notAnalyzed[photo.id] != photo.modificationDate
        }
        return analysis.photoModificationDate != photo.modificationDate
      }
      notAnalyzedBefore = Dictionary(
        notUpToDate.filter { stored[$0.id] == nil && notAnalyzed[$0.id] == $0.modificationDate }
          .map { ($0.id, $0.modificationDate) }, uniquingKeysWith: { $1 })
    }
    let (read, analyzing) = (Set(photos.map(\.id)), Set(toAnalyze.map(\.id)))
    return Reconciliation(
      upToDate: upToDate, toAnalyze: toAnalyze, notAnalyzedBefore: notAnalyzedBefore,
      leavesOutPhotosOfAnotherVersion: notUpToDate.contains {
        stored[$0.id] != nil && !analyzing.contains($0.id)
      },
      outdated: Set(stored.keys).filter { !read.contains($0) || analyzing.contains($0) })
  }

  /// Takes the Photos as those a Scan, or a Check, read, and counts afresh
  /// as it found them: those with an Analysis of the Photo as it is as
  /// analyzed, and those a Check leaves to the next Scan since they could
  /// not be analyzed before as not analyzed. Those a Scan could not analyze
  /// before it tries again, and so counts none.
  private func takeThePhotosRead(_ photos: [Photo], as found: Reconciliation) {
    self.photos = photos
    photosAnalyzed = found.upToDate.count
    photosNotAnalyzed = found.notAnalyzedBefore.count
  }

  /// The Photos that the last complete Scan, and each Check since, could
  /// not analyze (`photosLeftToTheNextScan`), which it reads from the store
  /// the first time. None where the store cannot hand them out, and a later
  /// call reads them again.
  private func thePhotosNotAnalyzed() async -> [Photo.ID: Date] {
    if let photosLeftToTheNextScan { return photosLeftToTheNextScan }
    guard let stored = try? await store.photosNotAnalyzed() else { return [:] }
    // Those a Scan or a Check left meanwhile take their place.
    let left = photosLeftToTheNextScan ?? stored
    photosLeftToTheNextScan = left
    return left
  }

  /// Takes the Photos given as those left to the next Scan, and saves them,
  /// after the last Scan's outcomes and the Photos taken before, so that the
  /// store keeps the last.
  private func leaveToTheNextScan(_ photos: [Photo.ID: Date]) {
    photosLeftToTheNextScan = photos
    let store = store
    // Photos that cannot be saved are tried again by the next Check after
    // the app's next launch.
    savingTheLastScan.then { try? await store.save(photosNotAnalyzed: photos) }
  }

  /// Analyzes the Photos given, for a Scan or a Check, in its task, up to
  /// `analysesAtOnce` at a time and off the main actor, counting each as it
  /// completes, with the Scan's progress where it shows it, and saves their
  /// Analyses in batches of `batchSize`, and the rest when it stops; and
  /// returns the Analyses made, and the Photos it could not analyze, with
  /// their modification dates. A Photo that fails does not stop it. Once its
  /// task is cancelled, it starts no further analysis, saves every Analysis
  /// made at once, and returns once the analyses under way have ended,
  /// counting and saving those that made an Analysis all the same.
  private func analyze(_ toAnalyze: [Photo], showingProgress: Bool) async -> (
    made: [Analysis], notAnalyzed: [Photo.ID: Date]
  ) {
    let library = library
    let analyzer = analyzer
    let analysisVersion = analysisVersion
    return await withTaskGroup(of: Step.self) { group in
      // Ends once the Scan, or Check, stops, so that it saves what it
      // analyzed then, and not only once an analysis under way ends; or once
      // it has nothing left to analyze.
      group.addTask {
        await untilCancelled()
        return .stopped
      }
      var waiting = toAnalyze.makeIterator()
      var underWay = 0
      // A stopped Scan, or Check, starts no further analysis.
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
      var notAnalyzed: [Photo.ID: Date] = [:]
      // A stopped Scan, or Check, still takes every Analysis made: those made
      // before the stop that it had not yet taken, and those of the analyses
      // under way that end with one all the same.
      for await step in group {
        guard case .analyzed(let attempt) = step else {
          await save(unsaved)
          unsaved = []
          continue
        }
        underWay -= 1
        analyzeNext()
        if underWay == 0 { group.cancelAll() }
        switch attempt {
        case .analyzed(let analysis):
          unsaved.append(analysis)
          made.append(analysis)
          photosAnalyzed += 1
        case .failed(let photo):
          notAnalyzed[photo.id] = photo.modificationDate
          photosNotAnalyzed += 1
        case .cutShort:
          break
        }
        if showingProgress, !Task.isCancelled {
          progress = share(photosDone, of: photosInLibrary)
        }
        if unsaved.count == Self.batchSize {
          await save(unsaved)
          unsaved = []
        }
      }
      await save(unsaved)
      return (made, notAnalyzed)
    }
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

  /// Groups the Photos from their Analyses, as `publishPhotoGroups(of:from:)`
  /// does, as a Scan, or a Check, does once it is done with them, unless the
  /// Photo Groups shown are grouped from exactly those Analyses already, as
  /// where it analyzed nothing of an unchanged library: so that it computes
  /// no Distances again. Where it analyzed nothing, they may still leave out
  /// a Photo whose Analysis is up to date, as one missing from the library
  /// when the library check read it, which the User selected again for
  /// limited Access since; and then it groups them all the same.
  private func publishPhotoGroups(unlessShown photos: [Photo], from analyses: [Analysis]) async {
    guard await !lastGrouping.isOf(photos, groupedFrom: analyses) else { return }
    await publishPhotoGroups(of: photos, from: analyses)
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

  /// Publishes the Photo Groups found with the settings given.
  private func publish(_ found: [PhotoGroup], groupedWith settings: Settings) {
    grouped = found
    publishedSettings = settings
  }

  /// Saves the Photo Groups, after those published before, which it saves
  /// only where none were published since, so that the store keeps the last:
  /// unlike the saves `OneAfterTheOther` runs, it skips those that wait,
  /// since each saving holds every Photo Group, and they change as often as
  /// the User moves a slider.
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
    let (store, settings) = (store, settings)
    // Settings that cannot be saved still apply, until the app ends.
    savingSettings.then { try? await store.save(settings) }
  }

  /// Publishes `grouped` as `photoGroups`, each with the Decision that
  /// applies to it, and keeps them in the store as they show: the one place
  /// that sets them. Until the model has read the Decisions the store keeps,
  /// a Photo Group the store kept keeps the Decision it carries, and whether
  /// it changed since one, unless a Decision made since applies.
  private func applyTheDecisions() {
    photoGroups = decisions.applied(
      to: grouped, keepingThoseTheyCarry: !hasReadTheStoredDecisions)
    save(photoGroups)
  }

  /// Reads the order the store keeps, once, where the User has chosen none
  /// first. Where the store cannot hand it out, Newest stays until the User
  /// chooses one.
  private func readTheStoredOrder() async {
    guard !hasReadTheStoredOrder, let stored = try? await store.photoGroupOrder(),
      !hasReadTheStoredOrder
    else { return }
    hasReadTheStoredOrder = true
    appliedOrder = stored
  }

  /// Saves the order as it is, after the order chosen before, so that the
  /// store keeps the last.
  private func saveTheOrder() {
    let (store, order) = (store, appliedOrder)
    // An order that cannot be saved still applies, until the app ends.
    savingTheOrder.then { try? await store.save(order) }
  }

  /// Reads the Decisions the store keeps, once, before the model first
  /// groups the Photos: those made since take precedence. Where the store
  /// cannot hand them out, a later call reads them again.
  private func readTheStoredDecisions() async {
    guard !hasReadTheStoredDecisions, let stored = try? await store.decisions(),
      !hasReadTheStoredDecisions
    else { return }
    hasReadTheStoredDecisions = true
    decisions = Decisions(stored).merging(decisions)
  }

  /// Applies the User's Decision at once, as Done, Keep All and a toggle of
  /// Keep make one, and saves it, after every change of the stored Decisions
  /// made before it: returns once the store has saved it, or could not.
  private func apply(_ decision: Decision) async {
    decisions.insert(decision)
    await changeTheStoredDecisions { try await $0.save(decision) }
  }

  /// Changes the Decisions the store keeps, after every change made before,
  /// so that of two on the same Photos, the store keeps the later, and
  /// returns once the store has made it, or could not.
  private func changeTheStoredDecisions(
    _ change: @escaping @Sendable (any LibraryModelStore) async throws -> Void
  ) async {
    let store = store
    // The Decisions apply as the model holds them all the same, until the
    // app ends.
    await savingDecisions.then { try? await change(store) }.value
  }

  /// What the model keeps of the Photos it last grouped: the Photos, the
  /// Distances it kept of them, and the Analyses those were computed from,
  /// of each Photo one, whose findings grouping takes beside the Distances,
  /// and which tell whose Distances they still are.
  private struct LastGrouping {
    /// The Photos, in creation order, as the library handed them out.
    private let photos: [Photo]
    private let distances: KeptDistances
    /// The Analyses the Distances were computed from, by their Photos'
    /// identifiers, of the Photos that take part: a Photo without one takes
    /// none. Every Analysis the model groups carries the version it analyzes
    /// with.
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
    /// no part, as one edited since its Analysis, whose Distances are those
    /// of how it looked before, even once a later Analysis describes it, and
    /// as one without an Analysis takes none; a pair of a Photo not given
    /// joins nothing.
    func among(_ photos: [Photo]) -> LastGrouping {
      let editedSince = Set(
        photos.filter { photo in
          analyses[photo.id].map { $0.photoModificationDate != photo.modificationDate } ?? false
        }.map(\.id))
      return LastGrouping(
        photos: photos, distances: distances,
        analyses: analyses.filter { !editedSince.contains($0.key) })
    }

    /// Its Distances and Analyses, among the Photos given in place of its
    /// own, as the library check read them: every Photo that took part and
    /// that the library still holds takes part, as the library holds it,
    /// even one edited since its Analysis, until a Scan, or the Check,
    /// analyzes it again; a pair of a Photo that is gone joins nothing.
    func amongThoseStillThere(_ photos: [Photo]) -> LastGrouping {
      LastGrouping(photos: photos, distances: distances, analyses: analyses)
    }

    /// Whether its Photos are those given, and take part with exactly the
    /// Analyses given, no fewer and no other: so that it groups them as
    /// grouping them from those Analyses would, without the Distances
    /// computed again. A Photo missing from the library when the library
    /// check read it takes no part here, even once it is back with an
    /// up-to-date Analysis. Off the caller's actor, since it compares every
    /// Analysis.
    @concurrent
    func isOf(_ photos: [Photo], groupedFrom analyses: [Analysis]) async -> Bool {
      let given = Set(photos.map(\.id))
      return photos == self.photos
        && self.analyses.filter { given.contains($0.key) }
          == Dictionary(analyses.map { ($0.photoID, $0) }, uniquingKeysWith: { $1 })
    }

    /// The Photo Groups of its Photos, grouped again from its Distances with
    /// the settings given and ranked from its Analyses' findings, off the
    /// caller's actor, since the more pairs it keeps, the longer it takes. A
    /// Photo without an Analysis here takes no part.
    @concurrent
    func grouped(with settings: Settings) async -> [PhotoGroup] {
      let given = Set(photos.map(\.id))
      let findings = analyses.filter { given.contains($0.key) }.mapValues(\.findings)
      return Grouping.photoGroups(
        of: photos, findings: findings, distances: distances, settings: settings)
    }
  }

  /// What a task of a Scan's task group ends with: an analysis, or the watch
  /// for the Scan's stop.
  private enum Step: Sendable {
    case analyzed(AnalysisAttempt)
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
  private enum AnalysisAttempt: Sendable {
    /// The Photo got its Analysis.
    case analyzed(Analysis)
    /// The Photo got no Analysis, since its thumbnail did not come even with
    /// network access, or the analyzer could not analyze it.
    case failed(Photo)
    /// A stop cancelled the Photo's thumbnail or its analysis under way,
    /// which ended without one. The Photo did not fail.
    case cutShort
  }

  /// Analyzes the Photo's thumbnail: the one on the iPhone, or, where the
  /// iPhone holds none, the one the library fetched from iCloud. Its Analysis
  /// carries the version given.
  private nonisolated static func analyze(
    _ photo: Photo, library: any PhotoLibrary, analyzer: any PhotoAnalyzer, version: Int
  ) async -> AnalysisAttempt {
    guard let thumbnail = try? await library.thumbnail(of: photo),
      let findings = try? await analyzer.analyze(thumbnail.image)
    else {
      // A stop cancels the thumbnails and analyses under way, which then end
      // without one.
      return Task.isCancelled ? .cutShort : .failed(photo)
    }
    return .analyzed(
      Analysis(
        photoID: photo.id, photoModificationDate: photo.modificationDate, version: version,
        findings: findings, madeAt: .now))
  }
}
