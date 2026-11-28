import CoreGraphics

/// The library the app runs on without a launch argument, until it reads the
/// real one with PhotoKit and analyzes it with Vision (spec 0001): it holds no
/// Photo, so a Scan of it asks no analyzer anything.
struct EmptyPhotoLibrary: PhotoLibrary {
  enum Error: Swift.Error {
    case noPhoto
  }

  func photos() async -> [Photo] {
    []
  }

  func thumbnail(of photo: Photo) async throws -> CGImage {
    throw Error.noPhoto
  }
}

/// The analyzer beside the empty library, which never hands it a thumbnail.
struct NoAnalyzer: PhotoAnalyzer {
  func analyze(_ thumbnail: CGImage) async throws -> Analysis.Findings {
    throw EmptyPhotoLibrary.Error.noPhoto
  }
}
