import Foundation
import PhotoDupCleanerCore
import Testing

// What the Live Activity of a Scan's continued task says (spec 0002, The
// Scan in the background): "Looking through your photos", and the Photos the
// Scan is done with, of the library's, with their digits grouped as the
// locale groups them.

private let unitedStates = Locale(identifier: "en_US")

@Test func theLiveActivitysTitleSaysThatTheAppLooksThroughThePhotos() {
  #expect(ScanProgress.title == "Looking through your photos")
}

@Test(
  "The subtitle counts the Photos the Scan is done with, of the library's, grouping thousands",
  arguments: [
    (3_000, 8_000, "3,000 of 8,000"),
    (0, 12, "0 of 12"),
    (12, 12, "12 of 12"),
    (999, 999, "999 of 999"),
    (999, 1_000, "999 of 1,000"),
    (0, 0, "0 of 0"),
  ])
func theSubtitleCountsThePhotosDoneOfTheLibrarys(done: Int, inLibrary: Int, subtitle: String) {
  let progress = ScanProgress(photosDone: done, of: inLibrary)

  #expect(progress.subtitle(locale: unitedStates) == subtitle)
}

@Test func theSubtitleGroupsTheDigitsAsTheLocaleDoes() {
  let progress = ScanProgress(photosDone: 3_000, of: 8_000)

  #expect(progress.subtitle(locale: Locale(identifier: "de_DE")) == "3.000 of 8.000")
}
