import PhotoDupCleanerCore
import SwiftUI

/// A Photo Group in the list of the Photo Groups screen: its tier, how many
/// Photos it holds, the mark where it changed since the User's Decision,
/// their thumbnails in a row, its Keepers first, each with the Keeper badge,
/// and the rest after them, each in the rank order of its Suggestion, and its
/// largest Distance. The row is the link to the Photo Group screen, so its
/// thumbnails do not scroll, which would take a tap on them: those that do
/// not fit are cut off at its edge, and the Photo Group screen shows them
/// all.
struct PhotoGroupRow: View {
  let photoGroup: PhotoGroup
  let model: LibraryModel

  var body: some View {
    VStack(alignment: .leading, spacing: 8) {
      HStack(alignment: .firstTextBaseline) {
        Text(photoGroup.tier.name)
          .font(.headline)
        Spacer()
        Text("^[\(photoGroup.photos.count) Photo](inflect: true)")
          .font(.subheadline)
          .foregroundStyle(.secondary)
      }
      if photoGroup.hasChangedSinceItsDecision {
        ChangedSinceTheDecisionMark()
      }
      HStack(spacing: 4) {
        ForEach(photoGroup.rankedPhotosKeepersFirst) { ranked in
          KeeperBadgedThumbnail(
            photo: ranked.photo, isKeeper: photoGroup.keeps(ranked.id), model: model,
            namesTheKeeper: false
          )
          .frame(width: 72, height: 72)
        }
      }
      // As wide as the row, whatever the thumbnails' width: without a
      // minimum, the frame would take theirs where they are wider, and push
      // the whole row past the list's edges, the chevron off it.
      .frame(minWidth: 0, maxWidth: .infinity, alignment: .leading)
      .clipped()
      Text(largestDistanceOf: photoGroup)
        .font(.footnote.monospacedDigit())
        .foregroundStyle(.secondary)
    }
    .padding(.vertical, 4)
    .accessibilityElement(children: .contain)
  }
}

extension Text {
  /// "Largest Distance 0.213": the Photo Group's largest Distance, as the
  /// list and the Photo Group screen show it.
  init(largestDistanceOf photoGroup: PhotoGroup) {
    self.init("Largest Distance \(photoGroup.largestDistance.value, format: .distance)")
  }
}

extension FormatStyle where Self == FloatingPointFormatStyle<Float> {
  /// How the screens show a Distance: with three decimals, as 0.213. Copies
  /// lie under the Duplicate threshold of 0.10, Vision's copies of generated
  /// images from 0 to about 0.08 apart
  /// (docs/research/vision-photokit-swiftdata-in-tests.md), so two decimals
  /// would show most of them as 0.00 or 0.01 alike, where the User needs to
  /// tell them apart, for Calibration among others. A fourth decimal would
  /// show noise: Vision's Distance of one pair moves by 0.0004 with the
  /// device that computes it.
  static var distance: Self {
    .number.precision(.fractionLength(3))
  }
}

extension PhotoGroup.Tier {
  /// The tier's name on the screens.
  var name: LocalizedStringKey {
    switch self {
    case .duplicate: "Duplicate"
    case .similar: "Similar"
    }
  }
}

extension TierFilter {
  /// The filter's name on the screens: that of its tier, or "All".
  var name: LocalizedStringKey {
    switch self {
    case .all: "All"
    case .only(let tier): tier.name
    }
  }
}

/// "Changed since your Decision": the mark of a Photo Group whose Photos are
/// no longer those of the User's Decision, so that its Suggestion applies
/// (`PhotoGroup.hasChangedSinceItsDecision`), in the Photo Groups list and on
/// the Photo Group screen alike.
struct ChangedSinceTheDecisionMark: View {
  var body: some View {
    Label("Changed since your Decision", systemImage: "arrow.triangle.2.circlepath")
      .font(.subheadline)
      .foregroundStyle(.orange)
  }
}

/// A Photo's thumbnail, as `PhotoThumbnail` shows it, with the Keeper badge
/// at its top left where `isKeeper`, as where its Photo Group keeps it
/// (`PhotoGroup.keeps(_:)`): the Photo Groups list's and the Photo Group
/// screen's alike. The badge shows the word "Keeper" beside its seal where
/// `namesTheKeeper`, as the Photo Group screen's grid has room for; the
/// list's thumbnails have the seal alone.
struct KeeperBadgedThumbnail: View {
  let photo: Photo
  let isKeeper: Bool
  let model: LibraryModel
  let namesTheKeeper: Bool

  var body: some View {
    PhotoThumbnail(photo: photo, model: model)
      .overlay(alignment: .topLeading) {
        if isKeeper {
          KeeperBadge(showsItsName: namesTheKeeper)
            .padding(namesTheKeeper ? 6 : 4)
        }
      }
  }
}

/// The mark of a Keeper on its thumbnail: a seal, with the word "Keeper"
/// beside it where `showsItsName`. It reads "Keeper" either way.
struct KeeperBadge: View {
  let showsItsName: Bool

  var body: some View {
    Group {
      let label = Label("Keeper", systemImage: "checkmark.seal.fill")
      if showsItsName {
        label.labelStyle(.titleAndIcon)
      } else {
        label.labelStyle(.iconOnly)
      }
    }
    .font(.caption.bold())
    .foregroundStyle(.white)
    .padding(.horizontal, showsItsName ? 6 : 3)
    .padding(.vertical, 3)
    .background(.tint, in: .capsule)
    // One element, whether it shows the word or not.
    .accessibilityElement(children: .combine)
    .accessibilityIdentifier("Keeper")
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
