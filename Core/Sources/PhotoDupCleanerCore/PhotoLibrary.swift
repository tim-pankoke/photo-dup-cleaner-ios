import CoreGraphics

/// The photo library a Scan reads. For the app, the PhotoKit adapter of spec
/// 0001 is to implement it and read the real one; tests and UI tests read the
/// in-memory library of generated Photos (ADR 0003).
public protocol PhotoLibrary: Sendable {
  /// Every Photo of the library, hidden ones excluded, in creation order.
  func photos() async -> [Photo]

  /// A thumbnail of the Photo, which a Scan analyzes, of the size
  /// `photo.pixelSize.thumbnailSize`: fitted into 512 × 512.
  ///
  /// A Scan that stops cancels the thumbnails it is waiting for, and saves
  /// what it analyzed once the first of them has ended, so the library ends a
  /// cancelled request at once.
  func thumbnail(of photo: Photo) async throws -> CGImage
}
