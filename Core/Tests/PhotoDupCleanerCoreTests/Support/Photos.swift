import Foundation
import PhotoDupCleanerCore

/// A Photo identified as given, taken the given days after 1 June 2026, 10:00
/// UTC, and never edited, at the size of a Photo from an iPhone's camera.
func photo(_ id: Photo.ID, takenDaysLater days: Double = 0) -> Photo {
  let taken = Date(timeIntervalSince1970: 1_780_308_000) + days * 86_400
  return Photo(
    id: id, creationDate: taken, modificationDate: taken,
    pixelSize: PixelSize(width: 4032, height: 3024))
}
