#if DEBUG
  import CoreGraphics
  import PhotoDupCleanerCore

  struct Failure: Error {}

  /// The in-memory library, which hands out one Photo more that it does not
  /// hold, so that its thumbnail never comes.
  struct HandingOutAStranger: PhotoLibrary {
    let library: InMemoryPhotoLibrary
    let stranger: Photo

    var access: LibraryAccess {
      library.access
    }

    func requestFullAccess() async -> LibraryAccess {
      await library.requestFullAccess()
    }

    func photos() async -> [Photo] {
      await library.photos() + [stranger]
    }

    func thumbnail(of photo: Photo) async throws -> CGImage {
      try await library.thumbnail(of: photo)
    }
  }

  /// An analyzer that can analyze no thumbnail.
  struct FailingAnalyzer: PhotoAnalyzer {
    func analyze(_ thumbnail: CGImage) async throws -> Analysis.Findings {
      throw Failure()
    }
  }

  /// A store that can save nothing.
  struct FailingStore: AnalysisStore {
    func analyses() async throws -> [Analysis] {
      throw Failure()
    }

    func save(_ analyses: [Analysis]) async throws {
      throw Failure()
    }
  }
#endif
