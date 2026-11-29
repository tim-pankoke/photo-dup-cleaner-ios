import CoreGraphics

/// A thumbnail of a Photo, as the photo library hands it out to a Scan, and
/// which of the library's two requests brought it.
public struct Thumbnail: Sendable {
  public let image: CGImage
  /// Whether it came only with network access: the iPhone held none, so iOS
  /// fetched it from iCloud Photos.
  public let fetchedFromICloud: Bool

  public init(image: CGImage, fetchedFromICloud: Bool) {
    self.image = image
    self.fetchedFromICloud = fetchedFromICloud
  }
}
