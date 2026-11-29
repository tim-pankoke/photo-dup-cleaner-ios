#if DEBUG
  import Foundation
  import PhotoDupCleanerCore

  extension GeneratedPhoto {
    /// The same Photo, as the library hands it out once the User changed it,
    /// with the values given in place of its own: edited, cropped, or marked
    /// a favorite. It keeps its image, unless given another, as a crop so
    /// heavy that it shows something else gives it, and where the library
    /// finds it.
    func changed(
      modificationDate: Date? = nil, pixelSize: PixelSize? = nil, isFavorite: Bool? = nil,
      isEdited: Bool? = nil, isScreenshot: Bool? = nil, image: GeneratedImage? = nil
    ) -> GeneratedPhoto {
      GeneratedPhoto(
        Photo(
          id: photo.id, creationDate: photo.creationDate,
          modificationDate: modificationDate ?? photo.modificationDate,
          pixelSize: pixelSize ?? photo.pixelSize, isFavorite: isFavorite ?? photo.isFavorite,
          isEdited: isEdited ?? photo.isEdited, isScreenshot: isScreenshot ?? photo.isScreenshot),
        image: image ?? self.image, isHidden: isHidden, availability: availability)
    }

    /// The same Photo, edited the given seconds after it was last modified.
    func edited(after seconds: TimeInterval = 3_600) -> GeneratedPhoto {
      changed(modificationDate: photo.modificationDate + seconds, isEdited: true)
    }
  }
#endif
