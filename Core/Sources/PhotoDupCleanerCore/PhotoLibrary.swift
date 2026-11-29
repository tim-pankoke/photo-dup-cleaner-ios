import CoreGraphics

/// The photo library a Scan reads. For the app, the PhotoKit adapter
/// (`App/PhotoDupCleaner/PhotoKitLibrary.swift`) implements it and reads the
/// real one; tests and UI tests read the in-memory library of generated
/// Photos (ADR 0003), and the smoke test and the Readout read the
/// simulator's own library through the adapter.
public protocol PhotoLibrary: Sendable {
  /// What the User lets the app read of the library now. Reading it asks the
  /// User nothing.
  var access: LibraryAccess { get }

  /// Asks the User for full Access, where they have not yet been asked, as
  /// iOS does with its alert, and returns the Access they then have. Where
  /// they have been asked, it asks nothing and returns the Access as it is.
  func requestFullAccess() async -> LibraryAccess

  /// Every Photo of the library, hidden ones excluded, in creation order.
  func photos() async -> [Photo]

  /// A thumbnail of the Photo, which a Scan analyzes, of the size
  /// `photo.pixelSize.thumbnailSize`: fitted into 512 × 512. The library asks
  /// for it first without network access and, only where no image comes,
  /// again with it, so that iOS fetches from iCloud Photos only what the
  /// iPhone lacks, as `Thumbnail.onTheIPhoneOrFromICloud(_:)` asks; the
  /// thumbnail says which request brought it, and the Scan counts those
  /// fetched from iCloud. It throws where no thumbnail comes, even with
  /// network access.
  ///
  /// A Scan that stops cancels the thumbnails it is waiting for. It saves
  /// what it analyzed at once, but it ends, and the next Scan starts, only
  /// once they have ended, so the library ends a cancelled request as soon as
  /// it can, and asks no more with network access.
  func thumbnail(of photo: Photo) async throws -> Thumbnail

  /// The Photo's Original, at its full size and upright, for the full-screen
  /// view. The library asks for it with network access allowed, so that iOS
  /// fetches it from iCloud Photos where the iPhone lacks it. A Scan never
  /// asks for one. It throws where none comes.
  func original(of photo: Photo) async throws -> CGImage
}
