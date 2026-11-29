import PhotoDupCleanerCore
import SwiftUI

/// A Cluster in the list of the Clusters screen: its tier, how many Photos it
/// holds, and their thumbnails in a row, in creation order.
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
