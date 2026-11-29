import PhotoDupCleanerCore
import SwiftUI

/// A Cluster in the list of the Clusters screen: its tier, how many Photos it
/// holds, their thumbnails in a row, in creation order, and its largest
/// Distance.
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
      ScrollView(.horizontal) {
        HStack(spacing: 4) {
          ForEach(cluster.photos) { photo in
            PhotoThumbnail(photo: photo, model: model)
              .frame(width: 72, height: 72)
          }
        }
      }
      .scrollIndicators(.hidden)
      Text(
        "Largest Distance \(cluster.largestDistance.value, format: .number.precision(.fractionLength(2)))"
      )
      .font(.footnote.monospacedDigit())
      .foregroundStyle(.secondary)
    }
    .padding(.vertical, 4)
    .accessibilityElement(children: .contain)
    .accessibilityIdentifier("Cluster")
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
    case .duplicate: Cluster.Tier.duplicate.name
    case .similar: Cluster.Tier.similar.name
    }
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
