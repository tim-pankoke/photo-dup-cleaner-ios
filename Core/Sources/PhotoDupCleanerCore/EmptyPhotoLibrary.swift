import CoreGraphics

/// The library the app runs on without a launch argument, until it reads the
/// real one with PhotoKit and analyzes it with Vision (spec 0001): it holds no
/// Photo, so a Scan of it asks no analyzer anything. It has full Access, so
/// that it never asks the User for any.
struct EmptyPhotoLibrary: PhotoLibrary {
  enum Error: Swift.Error {
    case noPhoto
  }

  var access: LibraryAccess { .full }

  func requestFullAccess() async -> LibraryAccess {
    access
  }

  func photos() async -> [Photo] {
    []
  }

  func thumbnail(of photo: Photo) async throws -> Thumbnail {
    throw Error.noPhoto
  }

  func original(of photo: Photo) async throws -> CGImage {
    throw Error.noPhoto
  }
}

/// The analyzer beside the empty library, which never hands it a thumbnail:
/// it analyzes none.
struct EmptyLibraryAnalyzer: PhotoAnalyzer {
  enum Error: Swift.Error {
    case notAnalyzed
  }

  func analyze(_ thumbnail: CGImage) async throws -> Analysis.Findings {
    throw Error.notAnalyzed
  }
}
