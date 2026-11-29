import Foundation
import Observation

/// The one model the screens bind to. It is built from a photo library, an
/// analyzer and a store, so that tests and the Stand-ins can replace each.
@MainActor @Observable
public final class LibraryModel {
  public enum ScanState: Sendable, Hashable {
    /// No Scan has run since the app started.
    case idle
    case running
    /// The app left the foreground during the Scan, which stopped after
    /// saving what it analyzed. The app's return resumes it. The state lives
    /// in memory only: a launch after iOS terminated the app starts idle,
    /// and the next Scan continues where this one stopped.
    case paused
    /// The User cancelled the Scan, which stopped after saving what it
    /// analyzed. The next Scan continues where it stopped.
    case cancelled
    case complete
  }

  /// What the User lets the app read of the library.
  public private(set) var access: LibraryAccess

  /// Whether the first Scan waits for the User's answer to its request for
  /// full Access, while iOS's alert, or the Stand-ins', asks them.
  public private(set) var isAskingForAccess = false

  /// Where the User answers about the app's Access to the library.
  public var accessDialogs: AccessDialogs {
    library.accessDialogs
  }

  public private(set) var scanState = ScanState.idle
  /// The Photos the library handed out when a Scan last read it: the running
  /// one, or, until that has read the library, the last one. 0 until a Scan
  /// has read the library.
  public private(set) var photosInLibrary = 0
  /// The Photos of those that have an Analysis: those the store held when
  /// that Scan read it, and those analyzed since.
  public private(set) var photosAnalyzed = 0
  /// How far the running Scan has come, from 0 to 1: the share of the
  /// library's Photos that have an Analysis, so that a Scan that continues
  /// where the last one stopped starts where that one was. Nil while no Scan
  /// runs, and while the running one has not yet read the library and so
  /// cannot know how many Photos there are.
  public private(set) var progress: Double?

  /// Whether the app keeps the screen from locking: while a Scan runs, and
  /// only then, so that the Scan keeps going while the User watches it.
  public var keepsScreenAwake: Bool {
    scanState == .running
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
  /// paused one, and while the Access lets a Scan read the library or the
  /// User has not yet been asked, but not while they are.
  public var canStartScan: Bool {
    scanState != .running && scanState != .paused && !isAskingForAccess && !isWithoutAccess
  }

  private let library: any PhotoLibrary
  private let analyzer: any PhotoAnalyzer
  private let store: any AnalysisStore

  public init(library: any PhotoLibrary, analyzer: any PhotoAnalyzer, store: any AnalysisStore) {
    self.library = library
    self.analyzer = analyzer
    self.store = store
    access = library.access
  }

  /// How many Photos a Scan analyzes at once.
  private static let analysesAtOnce = 4
  /// How many new Analyses a Scan saves together.
  private static let batchSize = 100

  /// The running Scan, or the last one, which may still be waiting for its
  /// analyses under way after it stopped.
  private var scanTask: Task<Void, Never>?

  /// Runs a Scan, and returns once it has stopped: complete, cancelled or
  /// paused. Where `canStartScan` is false, it does nothing.
  ///
  /// Where the User has not yet been asked for Access, the first Scan asks
  /// for full Access, and runs only once they grant full or limited Access;
  /// it never asks again, and no other call of the model asks.
  ///
  /// A Scan first reads the library and the stored Analyses, and analyzes
  /// only the Photos without one, so that it continues where the last Scan
  /// stopped. It analyzes them up to `analysesAtOnce` at a time and off the
  /// main actor, publishing its counts and progress as each Photo completes,
  /// and saves the Analyses in batches of `batchSize`, and the rest when it
  /// stops.
  public func scan() async {
    guard canStartScan else { return }
    if access == .notYetAsked {
      isAskingForAccess = true
      access = await library.requestFullAccess()
      isAskingForAccess = false
      guard access.letsAScanRead else { return }
    }
    await start()
  }

  /// Cancels the running Scan. Its state is cancelled at once, it starts no
  /// further analysis, and it saves every Analysis made at once. It stops
  /// once the analyses under way have ended, after counting and saving those
  /// that made an Analysis all the same. Without a running Scan, it does
  /// nothing.
  public func cancel() {
    stop(as: .cancelled)
  }

  /// Pauses the running Scan, as the app does when it leaves the foreground:
  /// it stops as `cancel()` stops it, but its state is paused, so that
  /// `resume()` starts it again. Without a running Scan, it does nothing.
  public func pause() {
    stop(as: .paused)
  }

  /// Resumes a paused Scan, as the app does when it returns to the
  /// foreground: it runs a Scan, which continues where the paused one
  /// stopped, and returns once that has stopped. Without a paused Scan, it
  /// does nothing.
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

  /// Returns once the running Scan, or the last one, has stopped, as
  /// `scan()` does: a paused or cancelled one once its analyses under way
  /// have ended, after saving what it analyzed. Without a Scan, it returns
  /// at once. The app waits with it in the background, where iOS would
  /// otherwise suspend it before a paused Scan has saved.
  public func waitUntilTheScanStops() async {
    await scanTask?.value
  }

  /// Runs the Scan of `scan()` and `resume()`.
  private func start() async {
    scanState = .running
    let stopped = scanTask
    let task = Task {
      // A stopped Scan saves what it analyzed before this one reads the store.
      await stopped?.value
      await run()
    }
    scanTask = task
    await task.value
  }

  private func stop(as state: ScanState) {
    guard scanState == .running else { return }
    scanState = state
    progress = nil
    scanTask?.cancel()
  }

  /// The Scan of `scan()`, in its task, which a stop cancels. Once
  /// cancelled, it changes no state of the model but its counts: those of
  /// the library and the store, where it stopped while it read them, and of
  /// the Analyses made.
  private func run() async {
    let photos = await library.photos()
    // Without the store's Analyses, every Photo is analyzed again.
    let stored = Set((try? await store.analyses())?.map(\.photoID) ?? [])
    let toAnalyze = photos.filter { !stored.contains($0.id) }
    // Counted even by a Scan that stopped while it read: they are what the
    // library and the store hold.
    photosInLibrary = photos.count
    photosAnalyzed = photos.count - toAnalyze.count
    guard !Task.isCancelled else { return }
    progress = share(photosAnalyzed, of: photosInLibrary)
    let library = library
    let analyzer = analyzer
    await withTaskGroup(of: Step.self) { group in
      // Ends once the Scan stops, so that it saves what it analyzed then,
      // and not only once an analysis under way ends; or once it has nothing
      // left to analyze.
      group.addTask {
        await Self.untilCancelled()
        return .stopped
      }
      var waiting = toAnalyze.makeIterator()
      var underWay = 0
      // A stopped Scan starts no further analysis.
      func analyzeNext() {
        guard !Task.isCancelled, let photo = waiting.next() else { return }
        underWay += 1
        group.addTask {
          .analyzed(await Self.analysis(of: photo, library: library, analyzer: analyzer))
        }
      }
      for _ in 0..<Self.analysesAtOnce {
        analyzeNext()
      }
      if underWay == 0 { group.cancelAll() }
      var unsaved: [Analysis] = []
      // A stopped Scan still takes every Analysis made: those made before the
      // stop that it had not yet taken, and those of the analyses under way
      // that end with one all the same.
      for await step in group {
        guard case .analyzed(let analysis) = step else {
          await save(unsaved)
          unsaved = []
          continue
        }
        underWay -= 1
        analyzeNext()
        if underWay == 0 { group.cancelAll() }
        guard let analysis else { continue }
        unsaved.append(analysis)
        photosAnalyzed += 1
        if !Task.isCancelled {
          progress = share(photosAnalyzed, of: photosInLibrary)
        }
        if unsaved.count == Self.batchSize {
          await save(unsaved)
          unsaved = []
        }
      }
      await save(unsaved)
    }
    guard !Task.isCancelled else { return }
    progress = nil
    scanState = .complete
  }

  /// What a task of a Scan's task group ends with: an analysis, or the watch
  /// for the Scan's stop.
  private enum Step: Sendable {
    /// The Analysis of a Photo, or nil where the Photo could not be analyzed.
    case analyzed(Analysis?)
    case stopped
  }

  /// Returns once its task is cancelled.
  private nonisolated static func untilCancelled() async {
    let (cancelled, cancel) = AsyncStream<Void>.makeStream()
    await withTaskCancellationHandler {
      for await _ in cancelled {}
    } onCancel: {
      cancel.finish()
    }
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

  /// The Analysis of the Photo's thumbnail, or nil where the thumbnail does
  /// not come or the analyzer cannot analyze it.
  private nonisolated static func analysis(
    of photo: Photo, library: any PhotoLibrary, analyzer: any PhotoAnalyzer
  ) async -> Analysis? {
    guard let thumbnail = try? await library.thumbnail(of: photo),
      let findings = try? await analyzer.analyze(thumbnail)
    else { return nil }
    return Analysis(
      photoID: photo.id, photoModificationDate: photo.modificationDate,
      version: Analysis.currentVersion,
      findings: findings, madeAt: .now)
  }
}
