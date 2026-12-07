import PhotoDupCleanerCore
import SwiftUI

/// A Photo Group in the list of either tab: the day its newest Photo was taken,
/// by which Newest orders the list, how many Photos it holds, by which Most
/// Photos orders it first, the mark where it changed since the User's Decision,
/// and their thumbnails in a row, its Keepers first, each with the Keep mark
/// (`KeepCheckmark`), and the rest after them, each in the rank order of its
/// Suggestion. The row is the link to the Photo Group screen, so its thumbnails
/// do not scroll, which would take a tap on them: those that do not fit are cut
/// off at its edge, and the Photo Group screen shows them all.
struct PhotoGroupRow: View {
  let photoGroup: PhotoGroup
  let model: LibraryModel

  var body: some View {
    VStack(alignment: .leading, spacing: 8) {
      HStack(alignment: .firstTextBaseline, spacing: 8) {
        Text(photoGroup.date, format: Date.FormatStyle(date: .abbreviated, time: .omitted))
          .font(.headline)
          .accessibilityIdentifier("Date")
        Text(numberOfPhotosIn: photoGroup)
          .foregroundStyle(.secondary)
      }
      if photoGroup.hasChangedSinceItsDecision {
        ChangedSinceTheDecisionMark()
      }
      HStack(spacing: 4) {
        ForEach(photoGroup.rankedPhotosKeepersFirst) { ranked in
          PhotoThumbnail(photo: ranked.photo, model: model)
            .frame(width: 72, height: 72)
            .overlay(alignment: .bottomTrailing) {
              if photoGroup.keeps(ranked.id) {
                KeepCheckmark(isKept: true)
                  .font(.body)
                  .padding(4)
              }
            }
        }
      }
      // As wide as the row, whatever the thumbnails' width: without a
      // minimum, the frame would take theirs where they are wider, and push
      // the whole row past the list's edges, the chevron off it.
      .frame(minWidth: 0, maxWidth: .infinity, alignment: .leading)
      .clipped()
    }
    .padding(.vertical, 4)
    .accessibilityElement(children: .contain)
  }
}

extension Text {
  /// "6 photos": how many Photos the Photo Group holds, as the list and the
  /// title of the Photo Group screen show it.
  init(numberOfPhotosIn photoGroup: PhotoGroup) {
    self.init("^[\(photoGroup.photos.count) photo](inflect: true)")
  }
}

/// "Changed since your choice": the mark of a Photo Group whose Photos are
/// no longer those of the User's Decision, so that its Suggestion applies
/// (`PhotoGroup.hasChangedSinceItsDecision`), the same in the Photo Groups
/// list and on the Photo Group screen: in the app's notice orange, which
/// reads as worth a look, and not as an error (spec 0006, Colors).
struct ChangedSinceTheDecisionMark: View {
  var body: some View {
    Label("Changed since your choice", systemImage: "arrow.triangle.2.circlepath")
      .font(.subheadline)
      .foregroundStyle(Color(.notice))
  }
}

/// A Photo's thumbnail, filling its square, which the model loads once the
/// view appears: a gray square until it comes, and where none comes. Scaled
/// to fill, the thumbnail is wider or taller than the square, and is cut off
/// at its edges. The square alone takes a tap, and VoiceOver outlines it
/// alone: the part cut off reaches over the thumbnail beside it in a grid,
/// as on the Photo Group screen, and would take a tap meant for that one.
struct PhotoThumbnail: View {
  let photo: Photo
  let model: LibraryModel
  @State private var image: CGImage?

  var body: some View {
    Rectangle()
      .fill(.quaternary)
      .overlay {
        if let image {
          Image(image, scale: 1, label: Text("Photo"))
            .resizable()
            .scaledToFill()
            .accessibilityIdentifier("Thumbnail")
        }
      }
      .clipShape(.rect(cornerRadius: 6))
      .contentShape(.rect(cornerRadius: 6))
      .task(id: photo.id) {
        image = await model.thumbnail(of: photo)
      }
  }
}
