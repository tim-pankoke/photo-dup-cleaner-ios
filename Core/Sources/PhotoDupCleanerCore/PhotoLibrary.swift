import CoreGraphics

/// The photo library a Scan reads. For the app, the PhotoKit adapter of spec
/// 0001 is to implement it and read the real one; tests and UI tests read the
/// in-memory library of generated Photos (ADR 0003).
public protocol PhotoLibrary: Sendable {
  /// Every Photo of the library, hidden ones excluded, in creation order.
  func photos() async -> [Photo]

  /// A thumbnail of the Photo, which a Scan analyzes, of the size
  /// `photo.pixelSize.thumbnailSize`: fitted into 512 × 512. Without
  /// `networkAccessAllowed`, it comes from the iPhone only; with it, iOS may
  /// fetch it from iCloud Photos where the iPhone holds none. It throws where
  /// no thumbnail comes.
  ///
  /// A Scan asks without network access first, and with it only where no
  /// thumbnail came, so that it fetches from iCloud only what the iPhone
  /// lacks, and counts what it fetched. So the library follows
  /// `networkAccessAllowed` and nothing else: asked without it, it never
  /// asks again with it on its own.
  ///
  /// A Scan that stops cancels the thumbnails it is waiting for. It saves
  /// what it analyzed at once, but it ends, and the next Scan starts, only
  /// once they have ended, so the library ends a cancelled request as soon as
  /// it can.
  func thumbnail(of photo: Photo, networkAccessAllowed: Bool) async throws -> CGImage
}
