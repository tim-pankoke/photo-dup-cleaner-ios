import PhotoDupCleanerCore
import SwiftUI

/// The Photo Group screen, which a tap on a Photo Group in the list opens. It
/// shows the Photo Group as the model groups it now, with the Decision that
/// applies to it: of the model's Photo Groups, the one that shares the most
/// Photos with the Photo Group it opened on (`sharingTheMostPhotos(with:)`),
/// so that it follows that Photo Group through a Scan, and shows no Photo
/// that is gone. Where none shares any, it says that the Photo Group is gone.
struct PhotoGroupView: View {
  /// The identifiers of the Photos of the Photo Group it opened on.
  let opened: PhotoGroup.ID
  let model: LibraryModel

  var body: some View {
    if let photoGroup = model.photoGroups.sharingTheMostPhotos(with: opened) {
      PhotoGroupDetails(photoGroup: photoGroup, model: model)
    } else {
      ContentUnavailableView(
        "No Longer Similar", systemImage: "square.stack.3d.up.slash",
        description: Text("The photos you opened here are no longer similar to any others."))
    }
  }
}

/// A Photo Group on its screen: its number of Photos in the title, its tier,
/// the mark where it changed since the User's Decision, and a grid of its
/// Photos in the rank order of its Suggestion, each with its Keeper badge
/// where the Photo Group keeps it. A tap on the thumbnail of a Photo in the
/// grid toggles its Keeper mark, and where the mark stays, an alert says why;
/// a long press shows it full-screen (`FullScreenPhotoView`).
private struct PhotoGroupDetails: View {
  let photoGroup: PhotoGroup
  let model: LibraryModel
  /// Why the mark of the Photo the User tapped last stayed, while the alert
  /// says so.
  @State private var refusal: KeeperMarkRefusal?

  var body: some View {
    List {
      Section {
        if photoGroup.hasChangedSinceItsDecision {
          VStack(alignment: .leading, spacing: 4) {
            ChangedSinceTheDecisionMark()
            Text(
              "These are no longer the photos you chose from, so the app suggests again which to keep. Your choice returns once the same photos are together again."
            )
            .font(.footnote)
            .foregroundStyle(.secondary)
          }
        }
        LazyVGrid(
          columns: [GridItem(.adaptive(minimum: 140), spacing: 12, alignment: .top)], spacing: 16
        ) {
          ForEach(photoGroup.suggestion.rankedPhotos) { ranked in
            RankedPhotoCell(
              photo: ranked.photo, isKeeper: photoGroup.keeps(ranked.id), model: model
            ) {
              Task { refusal = await model.toggleKeeper(ranked.id, in: photoGroup.id) }
            }
          }
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("Grid")
      } header: {
        Text(photoGroup.tier.name)
          .textCase(nil)
      } footer: {
        Text(
          "Tap a photo to keep it, or to stop keeping it. Touch and hold a photo to see it full-screen."
        )
      }
    }
    .navigationTitle(Text(numberOfPhotosIn: photoGroup))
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
    case .favorite: "Favorites Are Always Kept"
    case .lastKeeper: "Keep at Least One Photo"
    }
  }

  /// What the alert says of why the mark stayed, and what the User can do.
  fileprivate var message: LocalizedStringKey {
    switch self {
    case .favorite:
      "This photo is a favorite. To stop keeping it, remove it from your favorites in Photos first."
    case .lastKeeper:
      "This is the only photo here marked Keep. Mark another one first."
    }
  }
}

/// A Photo of the Photo Group screen's grid: its thumbnail, with the Keeper
/// badge where its Photo Group keeps it; and whether it is a favorite or
/// edited, which the ranking puts first. A tap on its thumbnail runs `onTap`,
/// and a long press shows the Photo full-screen.
private struct RankedPhotoCell: View {
  let photo: Photo
  let isKeeper: Bool
  let model: LibraryModel
  let onTap: () -> Void

  var body: some View {
    VStack(alignment: .leading, spacing: 6) {
      KeeperBadgedThumbnail(photo: photo, isKeeper: isKeeper, model: model, namesTheKeeper: true)
        .aspectRatio(1, contentMode: .fit)
        .onTapGesture(perform: onTap)
        .showsFullScreenOnLongPress(photo, model: model)
      if photo.isFavorite || photo.isEdited {
        HStack(spacing: 8) {
          if photo.isFavorite {
            Label("Favorite", systemImage: "heart.fill")
          }
          if photo.isEdited {
            Label("Edited", systemImage: "slider.horizontal.3")
          }
        }
        .font(.caption)
      }
    }
    .accessibilityElement(children: .contain)
    .accessibilityIdentifier("Ranked Photo")
  }
}
