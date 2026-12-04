#if DEBUG
  import CoreGraphics
  import PhotoDupCleanerCore

  /// The in-memory library, which hands out its Photos to the first few Scans,
  /// library checks and deletions at once and to every later one only once
  /// the test lets them go, or the Scan stops, so that the test can look at
  /// a Scan before it has read the library, or a deletion before it has read
  /// the library again.
  struct HeldLibrary: PhotoLibrary {
    private let library: InMemoryPhotoLibrary
    private let gate: Gate

    /// Hands out its Photos at once to the first `letThrough` Scans.
    init(_ library: InMemoryPhotoLibrary, letThrough: Int = 0) {
      self.library = library
      gate = Gate(letThrough: letThrough)
    }

    /// Whether it holds back the reading of a Scan, of the library check, or
    /// of a deletion.
    var isHolding: Bool {
      gate.isHolding
    }

    /// Hands out the Photos to every Scan held back, and every later one.
    func letGo() {
      gate.letGo()
    }

    var access: LibraryAccess {
      library.access
    }

    func requestFullAccess() async -> LibraryAccess {
      await library.requestFullAccess()
    }

    func photos() async -> [Photo] {
      await gate.pass()
      return await library.photos()
    }

    func thumbnail(of photo: Photo) async throws -> Thumbnail {
      try await library.thumbnail(of: photo)
    }

    func original(of photo: Photo) async throws -> CGImage {
      try await library.original(of: photo)
    }

    /// Holds back a reading of the Photos by their identifiers, as right
    /// before a deletion, as it holds back a Scan's.
    func photos(identifiedBy photoIDs: Set<Photo.ID>) async -> [Photo] {
      await gate.pass()
      return await library.photos(identifiedBy: photoIDs)
    }

    func sizes(of photoIDs: Set<Photo.ID>) async -> [Photo.ID: Int] {
      await library.sizes(of: photoIDs)
    }

    func delete(_ photoIDs: Set<Photo.ID>) async -> DeletionAnswer {
      await library.delete(photoIDs)
    }
  }
#endif
