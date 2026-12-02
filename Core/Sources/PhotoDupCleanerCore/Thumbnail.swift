import CoreGraphics

/// A thumbnail of a Photo, as the photo library hands it out to a Scan, and
/// which of the library's two requests brought it.
public struct Thumbnail: Sendable {
  public let image: CGImage
  /// Whether it came only with network access: the iPhone held none, so iOS
  /// fetched it from iCloud Photos. The Readout lists it, so that a UI test
  /// checks the PhotoKit adapter; a Scan takes either alike.
  public let fetchedFromICloud: Bool

  public init(image: CGImage, fetchedFromICloud: Bool) {
    self.image = image
    self.fetchedFromICloud = fetchedFromICloud
  }

  /// The thumbnail as every photo library asks for it, with the request
  /// given (`PhotoLibrary.thumbnail(of:)`): first without network access,
  /// and, only where no image came, again with it, so that iOS fetches from
  /// iCloud Photos only what the iPhone lacks. It says which request brought
  /// it, and is nil where neither did.
  ///
  /// A request that throws ends it with that error, without asking again.
  /// Where its task is cancelled once the first request ended without an
  /// image, it throws `CancellationError` and asks no more with network
  /// access, so that a stopped Scan fetches nothing from iCloud.
  public static func onTheIPhoneOrFromICloud(
    _ request: (_ networkAccessAllowed: Bool) async throws -> CGImage?
  ) async throws -> Thumbnail? {
    if let image = try await request(false) {
      return Thumbnail(image: image, fetchedFromICloud: false)
    }
    try Task.checkCancellation()
    return try await request(true).map { Thumbnail(image: $0, fetchedFromICloud: true) }
  }
}
