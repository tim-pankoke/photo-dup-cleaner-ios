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
    /// saving what it analyzed. The app's return resumes it.
    case paused
    /// The User cancelled the Scan, which stopped after saving what it
    /// analyzed. The next Scan continues where it stopped.
    case cancelled
    case complete
  }

  public private(set) var scanState = ScanState.idle
  /// The Photos the library handed out to the running Scan, or to the last
  /// one. A Scan counts from 0 until it has read the library.
  public private(set) var photosInLibrary = 0
  /// The Photos of the library that have an Analysis: those the store held
  /// when the running Scan, or the last one, read it, and those that Scan has
  /// analyzed since. A Scan counts from 0 until it has read the library.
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

  /// Whether `scan()` starts a Scan, and so whether the screen offers it:
  /// while no Scan runs and none is paused, since the app's return resumes a
  /// paused one.
  public var canStartScan: Bool {
    scanState != .running && scanState != .paused
  }

  private let library: any PhotoLibrary
  private let analyzer: any PhotoAnalyzer
  private let store: any AnalysisStore

  public init(library: any PhotoLibrary, analyzer: any PhotoAnalyzer, store: any AnalysisStore) {
    self.library = library
    self.analyzer = analyzer
    self.store = store
  }

  /// How many Photos a Scan analyzes at once.
  private static let analysesAtOnce = 4
  /// How many new Analyses a Scan saves together.
  private static let batchSize = 100

  /// The running Scan, or the last one, which may still be saving what it
  /// analyzed after it stopped.
  private var scanTask: Task<Void, Never>?

  /// Runs a Scan, and returns once it has stopped: complete, cancelled or
  /// paused. Where `canStartScan` is false, it does nothing.
  ///
  /// A Scan first reads the library and the stored Analyses, and analyzes
  /// only the Photos without one, so that it continues where the last Scan
  /// stopped. It analyzes them up to `analysesAtOnce` at a time and off the
  /// main actor, publishing its counts and progress as each Photo completes,
  /// and saves the Analyses in batches of `batchSize`, and the rest when it
  /// stops.
  public func scan() async {
    guard canStartScan else { return }
    await start()
  }

  /// Cancels the running Scan. Its state is cancelled at once, and it starts
  /// no further analysis. It stops once the analyses under way have ended,
  /// after counting and saving every Analysis made. Without a running Scan,
  /// it does nothing.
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
  public func resume() async {
    guard scanState == .paused else { return }
    await start()
  }

  /// Runs the Scan of `scan()` and `resume()`.
  private func start() async {
    scanState = .running
    photosInLibrary = 0
    photosAnalyzed = 0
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
  /// cancelled, it changes no state of the model but its count of the
  /// Analyses made.
  private func run() async {
    let photos = await library.photos()
    // Without the store's Analyses, every Photo is analyzed again.
    let stored = Set((try? await store.analyses())?.map(\.photoID) ?? [])
    guard !Task.isCancelled else { return }
    let toAnalyze = photos.filter { !stored.contains($0.id) }
    photosInLibrary = photos.count
    photosAnalyzed = photos.count - toAnalyze.count
    progress = share(photosAnalyzed, of: photosInLibrary)
    let library = library
    let analyzer = analyzer
    await withTaskGroup(of: Analysis?.self) { group in
      var waiting = toAnalyze.makeIterator()
      // A stopped Scan starts no further analysis.
      func analyzeNext() {
        guard !Task.isCancelled, let photo = waiting.next() else { return }
        group.addTask { await Self.analysis(of: photo, library: library, analyzer: analyzer) }
      }
      for _ in 0..<Self.analysesAtOnce {
        analyzeNext()
      }
      var unsaved: [Analysis] = []
      // A stopped Scan still takes every Analysis made: those made before the
      // stop that it had not yet taken, and those of the analyses under way
      // that end with one all the same.
      for await analysis in group {
        analyzeNext()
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
