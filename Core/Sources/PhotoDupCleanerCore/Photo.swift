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

  public init(
    id: ID, creationDate: Date, modificationDate: Date, pixelSize: PixelSize,
    isFavorite: Bool = false, isEdited: Bool = false, isScreenshot: Bool = false
  ) {
    self.id = id
    self.creationDate = creationDate
    self.modificationDate = modificationDate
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
}
