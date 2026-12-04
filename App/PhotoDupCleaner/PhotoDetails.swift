import PhotoDupCleanerCore
import SwiftUI

// What the Photo Group screen and the full-screen view say of a Photo, so
// that the User can choose without numbers that only the app knows: when it
// was taken, its resolution, and a heart where it is a favorite.

extension Text {
  /// "Jun 1, 2026 at 11:00 AM": when the Photo was taken, or saved again as a
  /// copy, as the locale writes a day and a time.
  init(whenTaken photo: Photo) {
    self.init(photo.creationDate, format: Date.FormatStyle(date: .abbreviated, time: .shortened))
  }

  /// "4032 × 3024": the Photo's width and height in pixels, as Photos shows
  /// them, without the separator of thousands.
  init(resolutionOf photo: Photo) {
    self.init(verbatim: "\(photo.pixelSize.width) × \(photo.pixelSize.height)")
  }
}

/// The heart of a favorite, which VoiceOver reads as "Favorite".
struct FavoriteHeart: View {
  var body: some View {
    Image(systemName: "heart.fill")
      .foregroundStyle(.white)
      .shadow(color: .black.opacity(0.5), radius: 1)
      .accessibilityLabel("Favorite")
  }
}
