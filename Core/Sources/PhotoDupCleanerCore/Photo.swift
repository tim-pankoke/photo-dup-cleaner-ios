import CoreGraphics
import Foundation

/// One image of the photo library, as the library hands it out. Its favorite,
/// edited and screenshot status come from the library at every Scan.
public struct Photo: Sendable, Hashable, Identifiable {
  /// The library's identifier of the Photo.
  public typealias ID = String

  public let id: ID
  public let creationDate: Date
  /// Changes when the Photo is edited, so that a Scan can tell an edited
  /// Photo from its Analysis.
  public let modificationDate: Date
  public let pixelSize: PixelSize
  public let isFavorite: Bool
  /// Whether the Photo carries edits (`hasAdjustments` in PhotoKit).
  public let isEdited: Bool
  public let isScreenshot: Bool

  /// The Photo with the dates the library gives it, where it gives any. A
  /// Photo without a creation date counts as taken before every other, as
  /// PhotoKit sorts it, and one without a modification date as modified when
  /// it was taken.
  public init(
    id: ID, creationDate: Date?, modificationDate: Date?, pixelSize: PixelSize,
    isFavorite: Bool = false, isEdited: Bool = false, isScreenshot: Bool = false
  ) {
    let creationDate = creationDate ?? .distantPast
    self.id = id
    self.creationDate = creationDate
    self.modificationDate = modificationDate ?? creationDate
    self.pixelSize = pixelSize
    self.isFavorite = isFavorite
    self.isEdited = isEdited
    self.isScreenshot = isScreenshot
  }
}

/// The size of a Photo or a thumbnail, in pixels.
public struct PixelSize: Sendable, Hashable {
  public let width: Int
  public let height: Int

  public init(width: Int, height: Int) {
    self.width = width
    self.height = height
  }

  /// The size of the image, as a library hands out a thumbnail or an
  /// Original.
  public init(of image: CGImage) {
    self.init(width: image.width, height: image.height)
  }

  /// The size of the thumbnail of a Photo of this size, which a Scan
  /// analyzes, and which every photo library hands out: fitted into 512 × 512
  /// with the Photo's aspect, as spec 0001 has the PhotoKit adapter ask for,
  /// and never larger than the Photo.
  public var thumbnailSize: PixelSize {
    let scale = min(1, 512 / Double(max(width, height)))
    return PixelSize(
      width: Int((Double(width) * scale).rounded()),
      height: Int((Double(height) * scale).rounded()))
  }
}
