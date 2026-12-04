#if DEBUG
  import CoreGraphics
  import PhotoDupCleanerCore

  /// The in-memory library, which hands out its Photos to the first few Scans
  /// at once and to every later one only once the test lets them go, or the
  /// Scan stops, so that the test can look at a Scan before it has read the
  /// library.
  struct HeldLibrary: PhotoLibrary {
    private let library: InMemoryPhotoLibrary
    private let gate: Gate

    /// Hands out its Photos at once to the first `letThrough` Scans.
    init(_ library: InMemoryPhotoLibrary, letThrough: Int = 0) {
      self.library = library
      gate = Gate(letThrough: letThrough)
    }

    /// Whether it holds back the reading of a Scan, or of the library check.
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
  }
#endif
