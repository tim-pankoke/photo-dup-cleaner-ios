#if DEBUG
  import CoreGraphics
  import Synchronization

  /// The Stand-in for the photo library (ADR 0003): it holds generated Photos
  /// in memory and hands them out as spec 0001 has the PhotoKit adapter hand
  /// out the real ones.
  public final class InMemoryPhotoLibrary: PhotoLibrary {
    public enum Error: Swift.Error, Equatable {
      case noSuchPhoto(Photo.ID)
      /// The Photo is only in iCloud Photos, and the thumbnail was asked for
      /// without network access.
      case notOnTheIPhone(Photo.ID)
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

    /// A library of the Photos given, which takes `pace` for each thumbnail,
    /// so that a Scan can be watched, and caught, as it runs. A thumbnail
    /// whose task is cancelled ends at once, without one.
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

    /// The Photos whose thumbnails were asked for, with or without network
    /// access, in the order asked, so that a test can tell which Photos a
    /// Scan read.
    public var thumbnailRequests: [Photo.ID] {
      requests.withLock { $0.map(\.photoID) }
    }

    /// The Photos whose thumbnails were asked for with network access, in the
    /// order asked, so that a test can tell which Photos a Scan would have
    /// fetched from iCloud where the iPhone held none.
    public var thumbnailRequestsWithNetworkAccess: [Photo.ID] {
      requests.withLock { $0.filter(\.networkAccessAllowed).map(\.photoID) }
    }

    public func photos() async -> [Photo] {
      generatedPhotos.withLock { $0 }.filter { !$0.isHidden }.map(\.photo).sorted {
        $0.creationDate < $1.creationDate
      }
    }

    public func thumbnail(of photo: Photo, networkAccessAllowed: Bool) async throws -> CGImage {
      requests.withLock {
        $0.append(Request(photoID: photo.id, networkAccessAllowed: networkAccessAllowed))
      }
      let generated = generatedPhotos.withLock { photos in
        photos.first { $0.photo.id == photo.id }
      }
      guard let generated else { throw Error.noSuchPhoto(photo.id) }
      try await Task.sleep(for: pace)
      switch generated.availability {
      case .onTheIPhone: break
      case .onlyInICloud: guard networkAccessAllowed else { throw Error.notOnTheIPhone(photo.id) }
      case .unavailable: throw Error.unavailable(photo.id)
      }
      return generated.image.render(generated.photo.pixelSize.thumbnailSize)
    }
  }
#endif
