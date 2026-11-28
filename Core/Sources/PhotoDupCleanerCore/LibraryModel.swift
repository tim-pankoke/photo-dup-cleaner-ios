import Foundation
import Observation

/// The one model the screens bind to. It is built from a photo library, an
/// analyzer and a store, so that tests and the stand-ins can replace each.
@MainActor @Observable
public final class LibraryModel {
  public enum ScanState: Sendable, Hashable {
    /// No Scan has run since the app started.
    case idle
    case running
    case complete
  }

  public private(set) var scanState = ScanState.idle
  /// The Photos the library handed out to the last Scan.
  public private(set) var photosInLibrary = 0
  /// The Photos the last Scan analyzed.
  public private(set) var photosAnalyzed = 0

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

  /// Runs a Scan: analyzes every Photo the library hands out, up to
  /// `analysesAtOnce` at a time and off the main actor, and saves the
  /// Analyses in batches of `batchSize`, and the rest when it ends. While a
  /// Scan runs, starting another does nothing.
  public func scan() async {
    guard scanState != .running else { return }
    scanState = .running
    photosAnalyzed = 0
    let photos = await library.photos()
    photosInLibrary = photos.count
    let library = library
    let analyzer = analyzer
    var unsaved: [Analysis] = []
    await withTaskGroup(of: Analysis?.self) { group in
      var waiting = photos.makeIterator()
      func analyzeNext() {
        guard let photo = waiting.next() else { return }
        group.addTask { await Self.analysis(of: photo, library: library, analyzer: analyzer) }
      }
      for _ in 0..<Self.analysesAtOnce {
        analyzeNext()
      }
      for await analysis in group {
        analyzeNext()
        guard let analysis else { continue }
        unsaved.append(analysis)
        photosAnalyzed += 1
        if unsaved.count == Self.batchSize {
          await save(unsaved)
          unsaved = []
        }
      }
    }
    await save(unsaved)
    scanState = .complete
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
