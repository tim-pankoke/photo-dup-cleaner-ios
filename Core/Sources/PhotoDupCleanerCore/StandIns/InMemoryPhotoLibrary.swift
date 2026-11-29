#if DEBUG
  import CoreGraphics
  import Synchronization

  /// The Stand-in for the photo library (ADR 0003): it holds generated Photos
  /// in memory and hands them out as spec 0001 has the PhotoKit adapter hand
  /// out the real ones.
  public final class InMemoryPhotoLibrary: PhotoLibrary {
    public enum Error: Swift.Error, Equatable {
      case noSuchPhoto(Photo.ID)
      /// The Photo's thumbnail never comes.
      case unavailable(Photo.ID)
    }

    private struct Request {
      let photoID: Photo.ID
      let networkAccessAllowed: Bool
    }

    private let generatedPhotos: Mutex<[GeneratedPhoto]>
    private let pace: Duration
    private let requests = Mutex<[Request]>([])

    /// A library of the Photos given, which takes `pace` for each request of
    /// a thumbnail, so that a Scan can be watched, and caught, as it runs: a
    /// thumbnail that comes only with network access takes it twice. A
    /// thumbnail whose task is cancelled ends at once, without one.
    public init(_ photos: [GeneratedPhoto], pace: Duration = .zero) {
      generatedPhotos = Mutex(photos)
      self.pace = pace
    }

    /// Holds the Photos given from now on, in place of those it held, as the
    /// library does after the User adds, edits or deletes Photos between
    /// Scans.
    public func change(to photos: [GeneratedPhoto]) {
      generatedPhotos.withLock { $0 = photos }
    }

    /// The Photos whose thumbnails were asked for, in the order asked, so
    /// that a test can tell which Photos a Scan read.
    public var thumbnailRequests: [Photo.ID] {
      requests.withLock { $0.filter { !$0.networkAccessAllowed }.map(\.photoID) }
    }

    /// The Photos whose thumbnails the library asked for again with network
    /// access, since none came without, in the order asked, so that a test
    /// can tell which Photos it would have fetched from iCloud.
    public var thumbnailRequestsWithNetworkAccess: [Photo.ID] {
      requests.withLock { $0.filter(\.networkAccessAllowed).map(\.photoID) }
    }

    public func photos() async -> [Photo] {
      generatedPhotos.withLock { $0 }.filter { !$0.isHidden }.map(\.photo).sorted {
        $0.creationDate < $1.creationDate
      }
    }

    /// Asks for the thumbnail as spec 0001 has the PhotoKit adapter ask:
    /// without network access first, and again with it where none came.
    public func thumbnail(of photo: Photo) async throws -> Thumbnail {
      record(photo.id, networkAccessAllowed: false)
      let generated = generatedPhotos.withLock { photos in
        photos.first { $0.photo.id == photo.id }
      }
      guard let generated else { throw Error.noSuchPhoto(photo.id) }
      try await Task.sleep(for: pace)
      if generated.availability == .onTheIPhone {
        return Thumbnail(image: thumbnailImage(of: generated), fetchedFromICloud: false)
      }
      // A cancelled request asks no more.
      try Task.checkCancellation()
      record(photo.id, networkAccessAllowed: true)
      try await Task.sleep(for: pace)
      guard generated.availability == .onlyInICloud else { throw Error.unavailable(photo.id) }
      return Thumbnail(image: thumbnailImage(of: generated), fetchedFromICloud: true)
    }

    private func record(_ photoID: Photo.ID, networkAccessAllowed: Bool) {
      requests.withLock {
        $0.append(Request(photoID: photoID, networkAccessAllowed: networkAccessAllowed))
      }
    }

    private func thumbnailImage(of generated: GeneratedPhoto) -> CGImage {
      generated.image.render(generated.photo.pixelSize.thumbnailSize)
    }
  }
#endif
