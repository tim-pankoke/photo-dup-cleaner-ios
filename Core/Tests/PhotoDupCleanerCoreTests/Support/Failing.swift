#if DEBUG
  import CoreGraphics
  import PhotoDupCleanerCore

  struct Failure: Error {}

  /// An analyzer that can analyze no thumbnail.
  struct FailingAnalyzer: PhotoAnalyzer {
    func analyze(_ thumbnail: CGImage) async throws -> Analysis.Findings {
      throw Failure()
    }
  }

  /// A store that can read, save and delete nothing.
  struct FailingStore: AnalysisStore {
    func analyses() async throws -> [Analysis] {
      throw Failure()
    }

    func save(_ analyses: [Analysis]) async throws {
      throw Failure()
    }

    func deleteAnalyses(of photoIDs: Set<Photo.ID>) async throws {
      throw Failure()
    }
  }
#endif
