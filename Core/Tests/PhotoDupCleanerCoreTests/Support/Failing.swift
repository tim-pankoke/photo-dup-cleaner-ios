#if DEBUG
  import CoreGraphics
  import Foundation
  import PhotoDupCleanerCore

  struct Failure: Error {}

  /// An analyzer that can analyze no thumbnail.
  struct FailingAnalyzer: PhotoAnalyzer {
    func analyze(_ thumbnail: CGImage) async throws -> Analysis.Findings {
      throw Failure()
    }
  }

  /// A store that can read, save and delete nothing: no Analysis, no
  /// Decision, no settings, no order, no Photo Group, no Scan outcome, and no
  /// Photo not analyzed.
  struct FailingStore: LibraryModelStore {
    func analyses() async throws -> [Analysis] {
      throw Failure()
    }

    func save(_ analyses: [Analysis]) async throws {
      throw Failure()
    }

    func deleteAnalyses(of photoIDs: Set<Photo.ID>) async throws {
      throw Failure()
    }

    func decisions() async throws -> [Decision] {
      throw Failure()
    }

    func save(_ decision: Decision) async throws {
      throw Failure()
    }

    func deleteDecisions(on photoIDs: [Set<Photo.ID>]) async throws {
      throw Failure()
    }

    func settings() async throws -> Settings? {
      throw Failure()
    }

    func save(_ settings: Settings) async throws {
      throw Failure()
    }

    func photoGroupOrder() async throws -> PhotoGroupOrder {
      throw Failure()
    }

    func save(_ order: PhotoGroupOrder) async throws {
      throw Failure()
    }

    func photoGroups() async throws -> [PhotoGroup] {
      throw Failure()
    }

    func save(_ photoGroups: [PhotoGroup]) async throws {
      throw Failure()
    }

    func scanOutcome() async throws -> ScanOutcome {
      throw Failure()
    }

    func save(_ outcome: ScanOutcome) async throws {
      throw Failure()
    }

    func photosNotAnalyzed() async throws -> [Photo.ID: Date] {
      throw Failure()
    }

    func save(photosNotAnalyzed: [Photo.ID: Date]) async throws {
      throw Failure()
    }
  }
#endif
