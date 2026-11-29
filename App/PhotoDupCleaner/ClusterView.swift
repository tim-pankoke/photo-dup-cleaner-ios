import PhotoDupCleanerCore
import SwiftUI

/// The Cluster screen, which a tap on a Cluster in the list opens. It shows
/// the Cluster as the model groups it now, with the Decision that applies to
/// it: of the model's Clusters, the one that shares the most Photos with the
/// Cluster it opened on (`sharingTheMostPhotos(with:)`), so that it follows
/// that Cluster through a Scan, and shows no Photo that is gone. Where none
/// shares any, it says that the Cluster is gone.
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

/// A Cluster on its screen: its tier in the title; the mark where it changed
/// since the User's Decision; its confidence and its largest Distance; a
/// grid of its Photos in the rank order of its Suggestion, each with its
/// Keeper badge where the Cluster keeps it, its rank, its score and its
/// components; and below them every pair of its Photos, with both
/// thumbnails, the pair's Distance and its time gap. A tap on the thumbnail
/// of a Photo in the grid toggles its Keeper mark, and where the mark stays,
/// an alert says why; a long press shows it full-screen
/// (`FullScreenPhotoView`).
private struct ClusterDetails: View {
  let cluster: Cluster
  let model: LibraryModel
  /// Why the mark of the Photo the User tapped last stayed, while the alert
  /// says so.
  @State private var refusal: KeeperMarkRefusal?

  var body: some View {
    let pairs = cluster.pairsWithTimeGaps
    let suggestion = cluster.suggestion
    let keepers = cluster.keepers
    List {
      Section {
        if cluster.hasChangedSinceItsDecision {
          VStack(alignment: .leading, spacing: 4) {
            ChangedSinceTheDecisionMark()
            Text(
              "Its Photos are no longer those you chose its Keepers among, so the app suggests them again. Your Decision returns once the Cluster holds those Photos again."
            )
            .font(.footnote)
            .foregroundStyle(.secondary)
          }
        }
        VStack(alignment: .leading, spacing: 4) {
          Text("Confidence \(suggestion.confidence.value, format: .score)")
          Text(largestDistanceOf: cluster)
        }
        .font(.subheadline.monospacedDigit())
        LazyVGrid(
          columns: [GridItem(.adaptive(minimum: 140), spacing: 12, alignment: .top)], spacing: 16
        ) {
          ForEach(suggestion.rankedPhotos) { ranked in
            RankedPhotoCell(ranked: ranked, isKeeper: keepers.contains(ranked.id), model: model) {
              Task { refusal = await model.toggleKeeper(ranked.id, in: cluster.id) }
            }
          }
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("Grid")
      } header: {
        Text("^[\(cluster.photos.count) Photo](inflect: true)")
      } footer: {
        Text(
          "Tap a Photo to keep it, or to stop keeping it; a long press shows it full-screen. The confidence is the first score less the second. – marks a component that does not count in this Cluster: face quality unless every Photo has a face, and any component on which its Photos are all equal."
        )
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
    .alert(
      refusal?.title ?? "", isPresented: isRefused, presenting: refusal,
      actions: { _ in Button("OK") {} }, message: { refusal in Text(refusal.message) })
  }

  /// Whether the alert says why a Photo's mark stayed; dismissing it ends
  /// the refusal.
  private var isRefused: Binding<Bool> {
    Binding(get: { refusal != nil }, set: { if !$0 { refusal = nil } })
  }
}

extension KeeperMarkRefusal {
  /// The title of the alert that says why the mark stayed.
  fileprivate var title: LocalizedStringKey {
    switch self {
    case .favorite: "Favorites Stay Keepers"
    case .lastKeeper: "A Cluster Keeps at Least One Photo"
    }
  }

  /// What the alert says of why the mark stayed, and what the User can do.
  fileprivate var message: LocalizedStringKey {
    switch self {
    case .favorite:
      "This Photo is a favorite, and a Cluster keeps every favorite. To stop keeping it, unfavorite it in Photos first."
    case .lastKeeper:
      "This Photo is the Cluster's last Keeper. Mark another Photo as a Keeper first."
    }
  }
}

/// A Photo of the Cluster screen's grid: its thumbnail, with the Keeper badge
/// where its Cluster keeps it; its rank and its score; whether it is a
/// favorite or edited, which the ranking puts first; and its value of each
/// component of the score, or – where the component does not count in its
/// Cluster. A tap on its thumbnail runs `onTap`, and a long press shows the
/// Photo full-screen.
private struct RankedPhotoCell: View {
  let ranked: Suggestion.RankedPhoto
  let isKeeper: Bool
  let model: LibraryModel
  let onTap: () -> Void

  var body: some View {
    VStack(alignment: .leading, spacing: 6) {
      RankedPhotoThumbnail(
        photo: ranked.photo, isKeeper: isKeeper, model: model, namesTheKeeper: true
      )
      .aspectRatio(1, contentMode: .fit)
      .onTapGesture(perform: onTap)
      .showsFullScreenOnLongPress(ranked.photo, model: model)
      HStack(alignment: .firstTextBaseline) {
        Text("Rank \(ranked.rank)")
          .font(.headline)
        Spacer()
        Text("Score \(ranked.score.value, format: .score)")
          .font(.subheadline.monospacedDigit())
      }
      if ranked.photo.isFavorite || ranked.photo.isEdited {
        HStack(spacing: 8) {
          if ranked.photo.isFavorite {
            Label("Favorite", systemImage: "heart.fill")
          }
          if ranked.photo.isEdited {
            Label("Edited", systemImage: "slider.horizontal.3")
          }
        }
        .font(.caption)
      }
      VStack(alignment: .leading, spacing: 2) {
        ForEach(Suggestion.Component.allCases, id: \.self) { component in
          if let score = ranked.components[component] {
            Text("\(Text(component.name)) \(score.value, format: .score)")
          } else {
            Text("\(Text(component.name)) –")
              .accessibilityLabel(Text("\(Text(component.name)) not counted"))
          }
        }
      }
      .font(.caption.monospacedDigit())
      .foregroundStyle(.secondary)
    }
    .accessibilityElement(children: .contain)
    .accessibilityIdentifier("Ranked Photo")
  }
}

extension Suggestion.Component {
  /// The component's name on the screens.
  var name: LocalizedStringKey {
    switch self {
    case .faceQuality: "Face quality"
    case .sharpness: "Sharpness"
    case .aesthetics: "Aesthetics"
    case .pixelCount: "Pixel count"
    }
  }
}

extension FormatStyle where Self == FloatingPointFormatStyle<Double> {
  /// How the screens show a Score, of a Photo or of one of its components,
  /// and a Confidence: their values with three decimals, as 0.734, as they
  /// show a Distance. Two Photos close enough to form a Cluster can score a
  /// few thousandths apart, and the confidence is that gap.
  static var score: Self {
    .number.precision(.fractionLength(3))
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
