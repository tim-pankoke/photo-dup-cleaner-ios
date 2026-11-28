import CoreGraphics

/// The photo library a Scan reads. The app's adapter reads the real one with
/// PhotoKit; tests and UI tests read the in-memory library of generated
/// Photos (ADR 0003).
public protocol PhotoLibrary: Sendable {
  /// Every Photo of the library, hidden ones excluded, in creation order.
  func photos() async -> [Photo]

  /// A thumbnail of the Photo, fitted into 512 × 512, which a Scan analyzes.
  func thumbnail(of photo: Photo) async throws -> CGImage
}
