#if DEBUG
  import CoreGraphics
  import Synchronization

  /// The Stand-in for the photo library (ADR 0003): it holds generated Photos
  /// in memory and hands them out as spec 0001 has the PhotoKit adapter hand
  /// out the real ones.
  public final class InMemoryPhotoLibrary: PhotoLibrary {
    public enum Error: Swift.Error, Equatable {
      case noSuchPhoto(Photo.ID)
    }

    private let generatedPhotos: [GeneratedPhoto]
    private let pace: Duration
    private let requests = Mutex<[Photo.ID]>([])

    /// A library of the Photos given, which takes `pace` for each thumbnail,
    /// so that a Scan can be watched as it runs.
    public init(_ photos: [GeneratedPhoto], pace: Duration = .zero) {
      generatedPhotos = photos
      self.pace = pace
    }

    /// The Photos whose thumbnails were asked for, in the order asked, so that
    /// a test can tell which Photos a Scan read.
    public var thumbnailRequests: [Photo.ID] {
      requests.withLock { $0 }
    }

    public func photos() async -> [Photo] {
      generatedPhotos.filter { !$0.isHidden }.map(\.photo).sorted {
        $0.creationDate < $1.creationDate
      }
    }

    public func thumbnail(of photo: Photo) async throws -> CGImage {
      requests.withLock { $0.append(photo.id) }
      guard let generated = generatedPhotos.first(where: { $0.photo.id == photo.id }) else {
        throw Error.noSuchPhoto(photo.id)
      }
      try await Task.sleep(for: pace)
      return generated.image.render(Self.thumbnailSize(of: generated.photo.pixelSize))
    }

    /// The size of a thumbnail of a Photo of the size given, the size spec
    /// 0001 has the PhotoKit adapter ask for: 512 × 512, aspect fit, and never
    /// larger than the Photo.
    public static func thumbnailSize(of size: PixelSize) -> PixelSize {
      let scale = min(1, 512 / Double(max(size.width, size.height)))
      return PixelSize(
        width: Int((Double(size.width) * scale).rounded()),
        height: Int((Double(size.height) * scale).rounded()))
    }
  }
#endif
