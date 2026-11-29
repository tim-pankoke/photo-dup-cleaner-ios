import PhotoDupCleanerCore
import Photos
import Synchronization
import UIKit

/// The PhotoKit adapter of spec 0001: the real photo library behind Core's
/// photo library protocol, which Core cannot read itself, since it builds for
/// the Mac too (ADR 0002). It reads only, and changes nothing in the library.
///
/// - **Access**: it asks for full Access, to read and write, though it only
///   reads, as iOS's alert offers it, and reports iOS's answer as the model
///   expects it.
/// - **Photos**: it fetches the library's Photos, which are its still images
///   and no video, hidden ones excluded, and of a burst only its key photo,
///   sorted by creation date.
/// - **Thumbnails**: it loads them fitted into 512 × 512, in high quality,
///   first without network access and, where no image comes, again with it
///   (`Thumbnail.onTheIPhoneOrFromICloud(_:)`). It follows the request's
///   network access and nothing else, so that iOS fetches from iCloud only
///   what the Scan counts.
/// - **Originals**: it loads them with network access allowed, for the
///   full-screen view. A Scan never asks for one.
///
/// No PhotoKit callback runs code isolated to the main actor. The adapter is
/// nonisolated, and so is every closure it hands PhotoKit, which calls some
/// on queues of its own: a closure isolated to the main actor would crash
/// there (`docs/research/vision-photokit-swiftdata-in-tests.md`, the Swift 6
/// trap of `performChanges`). It asks for Access with PhotoKit's async API,
/// which takes no closure of the app's. The image manager calls its handler
/// on the main thread, where nothing would crash, and the adapter's handler
/// only hands the image on.
nonisolated struct PhotoKitLibrary: PhotoLibrary {
  enum Error: Swift.Error {
    /// The library holds no Photo of the identifier, as once the User
    /// deleted it in Photos.
    case noSuchPhoto(Photo.ID)
    /// No thumbnail came, even with network access, as for a Photo only in
    /// iCloud while the iPhone is offline.
    case noThumbnail(Photo.ID)
    /// No Original came, even with network access.
    case noOriginal(Photo.ID)
  }

  var access: LibraryAccess {
    LibraryAccess(PHPhotoLibrary.authorizationStatus(for: .readWrite))
  }

  func requestFullAccess() async -> LibraryAccess {
    LibraryAccess(await PHPhotoLibrary.requestAuthorization(for: .readWrite))
  }

  func photos() async -> [Photo] {
    let options = PHFetchOptions()
    options.sortDescriptors = [NSSortDescriptor(key: "creationDate", ascending: true)]
    // PhotoKit's defaults, named, since the spec rests on them.
    options.includeHiddenAssets = false
    options.includeAllBurstAssets = false
    let assets = PHAsset.fetchAssets(with: .image, options: options)
    return assets.objects(at: IndexSet(integersIn: 0..<assets.count)).map(Photo.init)
  }

  func thumbnail(of photo: Photo) async throws -> Thumbnail {
    let asset = try Self.asset(of: photo)
    // 512 × 512, or the Photo's own size where it is smaller, since a
    // thumbnail is never larger than its Photo (`PixelSize.thumbnailSize`).
    let fitted = photo.pixelSize.thumbnailSize
    let side = CGFloat(max(fitted.width, fitted.height))
    let thumbnail = try await Thumbnail.onTheIPhoneOrFromICloud { networkAccessAllowed in
      try await Self.image(
        of: asset, fitting: CGSize(width: side, height: side), contentMode: .aspectFit,
        networkAccessAllowed: networkAccessAllowed)
    }
    guard let thumbnail else { throw Error.noThumbnail(photo.id) }
    return thumbnail
  }

  func original(of photo: Photo) async throws -> CGImage {
    let original = try await Self.image(
      of: try Self.asset(of: photo), fitting: PHImageManagerMaximumSize, contentMode: .default,
      networkAccessAllowed: true)
    guard let original else { throw Error.noOriginal(photo.id) }
    return original
  }

  private static func asset(of photo: Photo) throws -> PHAsset {
    guard
      let asset = PHAsset.fetchAssets(withLocalIdentifiers: [photo.id], options: nil).firstObject
    else { throw Error.noSuchPhoto(photo.id) }
    return asset
  }

  /// The image of the asset's current version, with its edits, as PhotoKit's
  /// image manager delivers it in high quality at the size given, and drawn
  /// upright; nil where none came. Where its task is cancelled, it cancels
  /// the request and throws `CancellationError`.
  private static func image(
    of asset: PHAsset, fitting size: CGSize, contentMode: PHImageContentMode,
    networkAccessAllowed: Bool
  ) async throws -> CGImage? {
    let options = PHImageRequestOptions()
    options.version = .current
    options.deliveryMode = .highQualityFormat
    options.resizeMode = .exact
    options.isNetworkAccessAllowed = networkAccessAllowed
    let image = try await ImageRequest().image(
      of: asset, fitting: size, contentMode: contentMode, options: options)
    return image.flatMap(upright)
  }

  /// The image as it shows: PhotoKit hands out some with an orientation that
  /// their CGImage does not carry, such as a Photo taken upright.
  private static func upright(_ image: UIImage) -> CGImage? {
    if image.imageOrientation == .up, let upright = image.cgImage { return upright }
    let format = UIGraphicsImageRendererFormat()
    format.scale = image.scale
    format.preferredRange = .standard
    return UIGraphicsImageRenderer(size: image.size, format: format)
      .image { _ in image.draw(at: .zero) }.cgImage
  }
}

/// One request of PhotoKit's image manager, which ends once: with what
/// PhotoKit delivers, or with `CancellationError` once its task is cancelled.
/// A cancelled request ends at once, since PhotoKit may then deliver nothing
/// at all, and PhotoKit stops working on it.
private nonisolated final class ImageRequest: Sendable {
  private struct State {
    var continuation: CheckedContinuation<UIImage?, any Error>?
    var id: PHImageRequestID?
    var isCancelled = false
  }

  private let state = Mutex(State())

  /// Asks PhotoKit for the image, and returns what it delivers: in high
  /// quality, once, on the main thread.
  func image(
    of asset: PHAsset, fitting size: CGSize, contentMode: PHImageContentMode,
    options: PHImageRequestOptions
  ) async throws -> UIImage? {
    try await withTaskCancellationHandler {
      try await withCheckedThrowingContinuation { continuation in
        let cancelled = state.withLock { state in
          state.continuation = continuation
          return state.isCancelled
        }
        guard !cancelled else { return end(.failure(CancellationError())) }
        let id = PHImageManager.default().requestImage(
          for: asset, targetSize: size, contentMode: contentMode, options: options
        ) { image, info in
          let cancelled = info?[PHImageCancelledKey] as? Bool ?? false
          self.end(cancelled ? .failure(CancellationError()) : .success(image))
        }
        let cancelledMeanwhile = state.withLock { state in
          state.id = id
          return state.isCancelled
        }
        if cancelledMeanwhile { PHImageManager.default().cancelImageRequest(id) }
      }
    } onCancel: {
      let id = state.withLock { state in
        state.isCancelled = true
        return state.id
      }
      if let id { PHImageManager.default().cancelImageRequest(id) }
      end(.failure(CancellationError()))
    }
  }

  /// Ends the request with the result, unless it has ended already.
  private func end(_ result: Result<UIImage?, any Error>) {
    let continuation = state.withLock { state in
      defer { state.continuation = nil }
      return state.continuation
    }
    continuation?.resume(with: result)
  }
}

extension LibraryAccess {
  /// The Access that PhotoKit's authorization status for reading and
  /// writing reports.
  fileprivate nonisolated init(_ status: PHAuthorizationStatus) {
    switch status {
    case .notDetermined: self = .notYetAsked
    case .authorized: self = .full
    case .limited: self = .limited
    case .denied: self = .denied
    case .restricted: self = .restricted
    // A status iOS may add one day: the app reads nothing under it.
    @unknown default: self = .denied
    }
  }
}

extension Photo {
  /// The Photo as the asset shows it now. A Photo without a creation date
  /// counts as taken before every other, as PhotoKit sorts it.
  fileprivate nonisolated init(_ asset: PHAsset) {
    let created = asset.creationDate ?? .distantPast
    self.init(
      id: asset.localIdentifier, creationDate: created,
      modificationDate: asset.modificationDate ?? created,
      pixelSize: PixelSize(width: asset.pixelWidth, height: asset.pixelHeight),
      isFavorite: asset.isFavorite, isEdited: asset.hasAdjustments,
      isScreenshot: asset.mediaSubtypes.contains(.photoScreenshot))
  }
}
