import CoreGraphics

/// The photo library a Scan reads. For the app, the PhotoKit adapter of spec
/// 0001 is to implement it and read the real one; tests and UI tests read the
/// in-memory library of generated Photos (ADR 0003).
public protocol PhotoLibrary: Sendable {
  /// What the User lets the app read of the library now. Reading it asks the
  /// User nothing.
  var access: LibraryAccess { get }

  /// Asks the User for full Access, where they have not yet been asked, as
  /// iOS does with its alert, and returns the Access they then have. Where
  /// they have been asked, it asks nothing and returns the Access as it is.
  func requestFullAccess() async -> LibraryAccess

  /// Where the User answers about the app's Access to the library: iOS's
  /// alert and picker, unless the library is a Stand-in.
  var accessDialogs: AccessDialogs { get }

  /// Every Photo of the library, hidden ones excluded, in creation order.
  func photos() async -> [Photo]

  /// A thumbnail of the Photo, which a Scan analyzes, of the size
  /// `photo.pixelSize.thumbnailSize`: fitted into 512 × 512.
  ///
  /// A Scan that stops cancels the thumbnails it is waiting for. It saves
  /// what it analyzed at once, but it ends, and the next Scan starts, only
  /// once they have ended, so the library ends a cancelled request as soon as
  /// it can.
  func thumbnail(of photo: Photo) async throws -> CGImage
}

extension PhotoLibrary {
  public var accessDialogs: AccessDialogs { .system }
}
