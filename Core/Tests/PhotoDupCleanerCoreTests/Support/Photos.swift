import Foundation
import PhotoDupCleanerCore

/// A Photo identified as given, taken the given days after 1 June 2026, 10:00
/// UTC, and never edited, at the size of a Photo from an iPhone's camera.
func photo(_ id: Photo.ID, takenDaysLater days: Double = 0) -> Photo {
  photo(id, takenSecondsLater: days * 86_400)
}

/// A Photo identified as given, taken the given seconds after 1 June 2026,
/// 10:00 UTC, and never edited, at the size of a Photo from an iPhone's camera,
/// or a screenshot.
func photo(_ id: Photo.ID, takenSecondsLater seconds: TimeInterval, isScreenshot: Bool = false)
  -> Photo
{
  let taken = Date(timeIntervalSince1970: 1_780_308_000) + seconds
  return Photo(
    id: id, creationDate: taken, modificationDate: taken,
    pixelSize: PixelSize(width: 4032, height: 3024), isScreenshot: isScreenshot)
}

/// Photos taken a second apart, one after another, identified as "photo-0"
/// on, so that each one's next 20 lie within the time window of it; those at
/// the positions `screenshots` are screenshots.
func photosASecondApart(_ count: Int, screenshots: Set<Int> = []) -> [Photo] {
  (0..<count).map {
    photo(
      "photo-\($0)", takenSecondsLater: TimeInterval($0), isScreenshot: screenshots.contains($0))
  }
}
