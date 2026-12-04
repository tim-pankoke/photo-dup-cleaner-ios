import PhotoDupCleanerCore
import Photos
import UIKit

/// The PhotoKit adapter of spec 0001: the real photo library behind Core's
/// photo library protocol, which Core cannot read itself, since it builds for
/// the Mac too (ADR 0002). It reads the library, and changes nothing in it but
/// deleting the Photos the User confirmed, in its one deletion request
/// (spec 0002, Deletion).
///
/// - **Access**: it asks for full Access, to read and write, as iOS's alert
///   offers it, and reports iOS's answer as the model expects it.
/// - **Photos**: it fetches the library's Photos, which are its still images
///   and no video, hidden ones excluded, and of a burst only its key photo,
///   sorted by creation date.
/// - **Thumbnails**: it asks for them at 512 × 512, aspect fit, with
///   high-quality delivery, first without network access and, where no image
///   comes, again with it (`Thumbnail.onTheIPhoneOrFromICloud(_:)`). PhotoKit
///   fits each into 512 × 512, and never scales a smaller Photo up, so that
///   each has the size `PixelSize.thumbnailSize` gives. It follows the
///   request's network access and nothing else, so that iOS fetches from
///   iCloud only what the iPhone lacks.
/// - **Originals**: it loads them with network access allowed, for the
///   full-screen view, in their own colors and dynamic range. A Scan never
///   asks for one.
/// - **Photos by their identifiers**: it fetches those of the library's
///   still images that it holds, as the deletion reads them again right
///   before it asks iOS.
/// - **Sizes**: from iOS 27 on, the sum of the sizes of each Photo's
///   resources, where PhotoKit knows every one, for the space a deletion
///   frees; before, none.
/// - **Deletion**: it deletes the Photos by their identifiers, all in one
///   block of changes, so that iOS asks the User once, and tells the User's
///   "Don't Allow" from a failure, whose reason it hands on as iOS gives it.
///
/// The Readout's UI test checks each but the deletion on the Seed, in the
/// simulator (`RealLibraryTests`). Other UI tests there delete Photos of the
/// Seed, and answer "Don't Allow", and check that the app changes nothing
/// else in the library, and `make check` fails where code outside builds for
/// the simulator would change it otherwise
/// (`.github/scripts/check-read-only.sh`).
///
/// No PhotoKit callback runs code isolated to the main actor. The adapter is
/// nonisolated, and so is every closure it hands PhotoKit, which calls some on
/// queues of its own: a closure isolated to the main actor would crash there
/// (`docs/research/vision-photokit-swiftdata-in-tests.md`, the Swift 6 trap of
/// `performChanges`), as the block of the deletion would. It asks for Access
/// with PhotoKit's async API, which takes no closure of the app's. PhotoKit's
/// image manager calls the handler on the main thread, where a handler isolated
/// to the main actor would not crash; so the Readout runs the adapter on an
/// image manager that calls it off the main thread
/// (`OffMainThreadImageManager`).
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

  /// The image manager that loads thumbnails and Originals.
  private let imageManager: PHImageManager

  /// The adapter, which loads images through the image manager given:
  /// PhotoKit's own, or in debug builds for the simulator the Readout's.
  init(imageManager: PHImageManager = .default()) {
    self.imageManager = imageManager
  }

  var access: LibraryAccess {
    LibraryAccess(PHPhotoLibrary.authorizationStatus(for: .readWrite))
  }

  func requestFullAccess() async -> LibraryAccess {
    LibraryAccess(await PHPhotoLibrary.requestAuthorization(for: .readWrite))
  }

  func photos() async -> [Photo] {
    let assets = PHAsset.fetchAssets(with: .image, options: Self.fetchOptions)
    return assets.objects(at: IndexSet(integersIn: 0..<assets.count)).map(Photo.init)
  }

  func photos(identifiedBy photoIDs: Set<Photo.ID>) async -> [Photo] {
    guard !photoIDs.isEmpty else { return [] }
    let assets = PHAsset.fetchAssets(
      withLocalIdentifiers: Array(photoIDs), options: Self.fetchOptions)
    // Still images alone, and no hidden one, as `photos()` hands them out,
    // whatever the fetch by identifier makes of the options.
    return assets.objects(at: IndexSet(integersIn: 0..<assets.count))
      .filter { $0.mediaType == .image && !$0.isHidden }.map(Photo.init)
  }

  /// From iOS 27 on, the sum of the sizes of each asset's resources, where
  /// PhotoKit knows every one; before, none, as PhotoKit then tells no size
  /// without loading the data (`docs/research/background-scan-and-deletion.md`).
  func sizes(of photoIDs: Set<Photo.ID>) async -> [Photo.ID: Int] {
    guard #available(iOS 27, *), !photoIDs.isEmpty else { return [:] }
    let assets = PHAsset.fetchAssets(withLocalIdentifiers: Array(photoIDs), options: nil)
    var sizes: [Photo.ID: Int] = [:]
    for asset in assets.objects(at: IndexSet(integersIn: 0..<assets.count)) {
      let resources = PHAssetResource.assetResources(for: asset)
      let known = resources.compactMap(\.dataSize)
      // A resource of an unknown size leaves the asset's unknown.
      guard !known.isEmpty, known.count == resources.count else { continue }
      sizes[asset.localIdentifier] = known.reduce(0, +)
    }
    return sizes
  }

  /// The app's one deletion request, which the check on changes lets pass
  /// alone (`.github/scripts/check-read-only.sh`): it deletes the assets of
  /// the identifiers in one block of changes, which is not isolated to the
  /// main actor, as PhotoKit runs it on a queue of its own. iOS asks the User
  /// first, and reports their "Don't Allow" as `PHPhotosError.userCancelled`.
  func delete(_ photoIDs: Set<Photo.ID>) async -> DeletionAnswer {
    let fetched = PHAsset.fetchAssets(withLocalIdentifiers: Array(photoIDs), options: nil)
    let assets = fetched.objects(at: IndexSet(integersIn: 0..<fetched.count))
    do {
      try await PHPhotoLibrary.shared().performChanges { @Sendable in
        PHAssetChangeRequest.deleteAssets(assets as NSArray)
      }
      return .deleted
    } catch let error as PHPhotosError where error.code == .userCancelled {
      return .declined
    } catch {
      return .failed(reason: error.localizedDescription)
    }
  }

  /// The options of every fetch of the library's Photos: sorted by creation
  /// date, without hidden ones, and of a burst only its key photo.
  private static var fetchOptions: PHFetchOptions {
    let options = PHFetchOptions()
    options.sortDescriptors = [NSSortDescriptor(key: "creationDate", ascending: true)]
    // PhotoKit's defaults, named, since the spec rests on them.
    options.includeHiddenAssets = false
    options.includeAllBurstAssets = false
    return options
  }

  func thumbnail(of photo: Photo) async throws -> Thumbnail {
    let asset = try Self.asset(of: photo)
    let thumbnail = try await Thumbnail.onTheIPhoneOrFromICloud { networkAccessAllowed in
      try await image(
        of: asset, fitting: CGSize(width: 512, height: 512), contentMode: .aspectFit,
        networkAccessAllowed: networkAccessAllowed, keepingItsRange: false)
    }
    guard let thumbnail else { throw Error.noThumbnail(photo.id) }
    return thumbnail
  }

  func original(of photo: Photo) async throws -> CGImage {
    let original = try await image(
      of: try Self.asset(of: photo), fitting: PHImageManagerMaximumSize, contentMode: .default,
      networkAccessAllowed: true, keepingItsRange: true)
    guard let original else { throw Error.noOriginal(photo.id) }
    return original
  }

  private static func asset(of photo: Photo) throws -> PHAsset {
    guard
      let asset = PHAsset.fetchAssets(withLocalIdentifiers: [photo.id], options: nil).firstObject
    else { throw Error.noSuchPhoto(photo.id) }
    return asset
  }

  /// The image of the asset's current version, with its edits, as the image
  /// manager delivers it in high quality at the size given, once, and drawn
  /// upright, `keepingItsRange` or not (`upright(_:keepingItsRange:)`); nil
  /// where none came. Where its task is cancelled, it cancels the request and
  /// throws `CancellationError` at once, since PhotoKit may then deliver
  /// nothing (`withCancellableRequest`).
  private func image(
    of asset: PHAsset, fitting size: CGSize, contentMode: PHImageContentMode,
    networkAccessAllowed: Bool, keepingItsRange: Bool
  ) async throws -> CGImage? {
    let options = PHImageRequestOptions()
    options.version = .current
    options.deliveryMode = .highQualityFormat
    options.resizeMode = .exact
    options.isNetworkAccessAllowed = networkAccessAllowed
    let imageManager = imageManager
    let image: UIImage? = try await withCancellableRequest { end in
      imageManager.requestImage(
        for: asset, targetSize: size, contentMode: contentMode, options: options
      ) { image, info in
        let cancelled = info?[PHImageCancelledKey] as? Bool ?? false
        end(cancelled ? .failure(CancellationError()) : .success(image))
      }
    } cancel: { id in
      imageManager.cancelImageRequest(id)
    }
    return image.flatMap { Self.upright($0, keepingItsRange: keepingItsRange) }
  }

  /// The image as it shows: PhotoKit hands out some with an orientation that
  /// their CGImage does not carry, such as a Photo taken upright, and those
  /// it draws again. `keepingItsRange`, as for an Original, it draws the
  /// image in its own pixel format and color space, so that it keeps its
  /// wide colors and its high dynamic range; otherwise, as for a thumbnail,
  /// which a Scan analyzes, in sRGB at 8 bits a channel.
  private static func upright(_ image: UIImage, keepingItsRange: Bool) -> CGImage? {
    if image.imageOrientation == .up, let upright = image.cgImage { return upright }
    // The image's own scale, pixel format and color space (UIImage.h).
    let format = image.imageRendererFormat
    if !keepingItsRange { format.preferredRange = .standard }
    return UIGraphicsImageRenderer(size: image.size, format: format)
      .image { _ in image.draw(at: .zero) }.cgImage
  }
}

extension LibraryAccess {
  /// The Access that PhotoKit's authorization status for reading and
  /// writing reports, case for case. It stays in the adapter, since Core
  /// imports no PhotoKit; Core decides what a status the app does not know
  /// becomes.
  fileprivate nonisolated init(_ status: PHAuthorizationStatus) {
    switch status {
    case .notDetermined: self = .notYetAsked
    case .authorized: self = .full
    case .limited: self = .limited
    case .denied: self = .denied
    case .restricted: self = .restricted
    @unknown default: self = .ofAnUnknownStatus
    }
  }
}

extension Photo {
  /// The Photo as the asset shows it now, where Core decides what a missing
  /// date becomes.
  fileprivate nonisolated init(_ asset: PHAsset) {
    self.init(
      id: asset.localIdentifier, creationDate: asset.creationDate,
      modificationDate: asset.modificationDate,
      pixelSize: PixelSize(width: asset.pixelWidth, height: asset.pixelHeight),
      isFavorite: asset.isFavorite, isEdited: asset.hasAdjustments,
      isScreenshot: asset.mediaSubtypes.contains(.photoScreenshot))
  }
}
