import PhotoDupCleanerCore
import SwiftUI

/// A Cluster in the list of the Clusters screen: its tier, how many Photos it
/// holds, their thumbnails in a row, in the rank order of its Suggestion, so
/// that its Keepers come first, each with the Keeper badge, and its largest
/// Distance. The row is the link to the Cluster screen, so its thumbnails do
/// not scroll, which would take a tap on them: those that do not fit are cut
/// off at its edge, and the Cluster screen shows them all.
struct ClusterRow: View {
  let cluster: Cluster
  let model: LibraryModel

  var body: some View {
    VStack(alignment: .leading, spacing: 8) {
      HStack(alignment: .firstTextBaseline) {
        Text(cluster.tier.name)
          .font(.headline)
        Spacer()
        Text("^[\(cluster.photos.count) Photo](inflect: true)")
          .font(.subheadline)
          .foregroundStyle(.secondary)
      }
      HStack(spacing: 4) {
        ForEach(cluster.suggestion.rankedPhotos) { ranked in
          PhotoThumbnail(photo: ranked.photo, model: model)
            .frame(width: 72, height: 72)
            .overlay(alignment: .topLeading) {
              if cluster.suggestion.keepers.contains(ranked.id) {
                KeeperBadge(showsItsName: false)
                  .padding(4)
              }
            }
        }
      }
      .frame(maxWidth: .infinity, alignment: .leading)
      .clipped()
      Text(largestDistanceOf: cluster)
        .font(.footnote.monospacedDigit())
        .foregroundStyle(.secondary)
    }
    .padding(.vertical, 4)
    .accessibilityElement(children: .contain)
  }
}

extension Text {
  /// "Largest Distance 0.213": the Cluster's largest Distance, as the list
  /// and the Cluster screen show it.
  init(largestDistanceOf cluster: Cluster) {
    self.init("Largest Distance \(cluster.largestDistance.value, format: .distance)")
  }
}

extension FormatStyle where Self == FloatingPointFormatStyle<Float> {
  /// How the screens show a Distance: with three decimals, as 0.213. Copies
  /// lie under the Duplicate threshold of 0.10, Vision's copies of generated
  /// images from 0 to about 0.08 apart
  /// (docs/research/vision-photokit-swiftdata-in-tests.md), so two decimals
  /// would show most of them as 0.00 or 0.01 alike, where the User needs to
  /// tell them apart, for Calibration among others. A fourth decimal would show noise: Vision's Distance of one
  /// pair moves by 0.0004 with the device that computes it.
  static var distance: Self {
    .number.precision(.fractionLength(3))
  }
}

extension Cluster.Tier {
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

/// The mark of a Keeper on its thumbnail: a seal, with the word "Keeper"
/// beside it where `showsItsName`, as the Cluster screen's grid has room for;
/// the Clusters list's thumbnails have the seal alone. It reads "Keeper"
/// either way.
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
/// view appears: a gray square until it comes, and where none comes.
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
      .task(id: photo.id) {
        image = await model.thumbnail(of: photo)
      }
  }
}
