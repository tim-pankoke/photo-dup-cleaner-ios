import PhotoDupCleanerCore
import SwiftUI

/// The Cluster screen, which a tap on a Cluster in the list opens. It shows
/// the Cluster as the model groups it now: of the model's Clusters, the one
/// that shares the most Photos with the Cluster it opened on
/// (`sharingTheMostPhotos(with:)`), so that it follows that Cluster through
/// a Scan, and shows no Photo that is gone. Where none shares any, it says
/// that the Cluster is gone.
struct ClusterView: View {
  /// The identifiers of the Photos of the Cluster it opened on.
  let opened: Cluster.ID
  let model: LibraryModel

  var body: some View {
    if let cluster = model.clusters.sharingTheMostPhotos(with: opened) {
      ClusterDetails(cluster: cluster, model: model)
    } else {
      ContentUnavailableView(
        "No Longer a Cluster", systemImage: "square.stack.3d.up.slash",
        description: Text("Since the last Scan, none of its Photos is in a Cluster."))
    }
  }
}

/// A Cluster on its screen: its tier in the title, a grid of its Photos in
/// creation order, its largest Distance, and below them every pair of its
/// Photos, with both thumbnails, the pair's Distance and its time gap. A long
/// press on a Photo in the grid shows it full-screen (`FullScreenPhotoView`).
private struct ClusterDetails: View {
  let cluster: Cluster
  let model: LibraryModel

  var body: some View {
    let pairs = cluster.pairsWithTimeGaps
    List {
      Section {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 96), spacing: 4)], spacing: 4) {
          ForEach(cluster.photos) { photo in
            PhotoThumbnail(photo: photo, model: model)
              .aspectRatio(1, contentMode: .fit)
              .showsFullScreenOnLongPress(photo, model: model)
          }
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("Grid")
        Text(largestDistanceOf: cluster)
          .font(.subheadline.monospacedDigit())
      } header: {
        Text("^[\(cluster.photos.count) Photo](inflect: true)")
      }
      Section {
        ForEach(pairs) { pair in
          PairRow(pair: pair, model: model)
        }
      } header: {
        Text("^[\(pairs.count) Pair](inflect: true)")
      }
    }
    .navigationTitle(Text("\(Text(cluster.tier.name)) Cluster"))
    .navigationBarTitleDisplayMode(.inline)
  }
}

/// A pair of a Cluster's Photos: both thumbnails, the earlier first, and the
/// pair's Distance and time gap.
private struct PairRow: View {
  let pair: Cluster.PairWithTimeGap
  let model: LibraryModel

  var body: some View {
    HStack(spacing: 12) {
      HStack(spacing: 4) {
        ForEach([pair.earlier, pair.later]) { photo in
          PhotoThumbnail(photo: photo, model: model)
            .frame(width: 64, height: 64)
        }
      }
      VStack(alignment: .leading, spacing: 4) {
        Text("Distance \(pair.distance.value, format: .distance)")
        Text("Time gap \(Duration.seconds(pair.timeGap), format: .timeGap)")
          .foregroundStyle(.secondary)
      }
      .font(.subheadline.monospacedDigit())
    }
    .accessibilityElement(children: .contain)
    .accessibilityIdentifier("Pair")
  }
}

extension FormatStyle where Self == Duration.UnitsFormatStyle {
  /// How the screens show a time gap: in days, hours, minutes and seconds,
  /// the two largest that it holds, as "1 minute, 30 seconds" or "90 days".
  static var timeGap: Self {
    .units(allowed: [.days, .hours, .minutes, .seconds], width: .wide, maximumUnitCount: 2)
  }
}
