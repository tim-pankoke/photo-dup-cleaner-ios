import CoreGraphics

/// The photo library a Scan reads, and a deletion deletes from. For the app,
/// the PhotoKit adapter (`App/PhotoDupCleaner/PhotoKitLibrary.swift`)
/// implements it and reads the real one; tests and UI tests read the
/// in-memory library of generated Photos (ADR 0003), and the smoke test and
/// the Readout read the simulator's own library through the adapter.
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
  /// thumbnail says which request brought it. It throws where no thumbnail
  /// comes, even with network access.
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

  /// The Photos of those identified that the library holds now, as
  /// `photos()` hands them out: hidden ones excluded, under limited Access
  /// only the selected ones, in creation order. A Photo that is gone is not
  /// among them. The Library Model reads them right before it asks iOS to
  /// delete Photos, to find those that changed since it last read them
  /// (spec 0002, Deletion).
  func photos(identifiedBy photoIDs: Set<Photo.ID>) async -> [Photo]

  /// The size in bytes of each Photo identified whose size the library
  /// knows: the sum of its resources, such as its original and its edited
  /// version, or the video of a Live Photo (`Photo.size(ofResources:)`),
  /// which deleting it frees once Recently Deleted is emptied. The sizes are
  /// optional: a Photo whose size the library does not know is not among
  /// them, nor is one it does not hold. PhotoKit knows none before iOS 27,
  /// and may not know a resource's (spec 0002, Deletion). The Library Model
  /// reads them for the deletion's summary (`LibraryModel.reclaimableSpace()`).
  func sizes(of photoIDs: Set<Photo.ID>) async -> [Photo.ID: Int]

  /// Asks iOS to delete the Photos identified, all in one request, so that
  /// iOS asks the User once, and returns iOS's answer once the User has
  /// answered and iOS is done. iOS moves the Photos it deletes to Recently
  /// Deleted in Photos, and with iCloud Photos deletes them from all the
  /// User's devices. Nothing but iOS ends the request: for some Photos, iOS
  /// never asks, and the request never returns (spec 0002, Further Notes).
  /// Only `LibraryModel.delete()` asks, behind the review and the summary.
  func delete(_ photoIDs: Set<Photo.ID>) async -> DeletionAnswer
}

/// How iOS answered the app's request to delete Photos (spec 0002,
/// Deletion).
public enum DeletionAnswer: Sendable, Hashable {
  /// The User allowed it in iOS's question, and iOS deleted the Photos.
  case deleted
  /// The User answered "Don't Allow", and iOS deleted nothing.
  case declined
  /// iOS could not delete the Photos, for the reason it gives.
  case failed(reason: String)
}
