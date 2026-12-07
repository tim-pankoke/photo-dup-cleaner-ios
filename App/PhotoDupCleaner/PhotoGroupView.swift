import PhotoDupCleanerCore
import SwiftUI

/// The Photo Group screen, which a tap on a Photo Group in a tab's list
/// opens. It shows the Photo Group as the model groups it now, with the
/// Decision that applies to it (`FollowedPhotoGroup`).
///
/// Once Done or Keep All reviewed the Photo Group it shows, the tab it was
/// opened from decides what follows (`TabNavigationStack`): on the Similar
/// Photos tab, the next Photo Group to review in the order chosen comes in
/// in place of the one reviewed, as a pushed screen does, from the trailing
/// edge, while the one reviewed leaves to the leading edge; under Reduce
/// Motion, it fades in instead (spec 0006, Reviewing). Where none is left,
/// and on the Reviewed tab, the screen returns to the list. The screen
/// shows the next itself, with SwiftUI's push transition, since the
/// navigation stack swaps a screen in its path for another without any
/// motion, and a push of the next onto the path would have its back button
/// lead to the one reviewed, not to the list. So the navigation bar stays,
/// and its title, one for both while they move, changes at once.
struct PhotoGroupView: View {
  /// The identifiers of the Photos of the Photo Group it opened on.
  let opened: PhotoGroup.ID
  let model: LibraryModel
  /// The Photo Group to show in place of the one identified once Done or
  /// Keep All reviewed it, which the tab decides; nil where the screen
  /// returns to the list.
  let photoGroupToOpen: @MainActor (_ afterReviewOf: PhotoGroup.ID) -> PhotoGroup?
  /// Returns to the tab's list.
  let returnToTheList: () -> Void
  /// The identifiers of the Photos of the Photo Group shown, where a review
  /// opened one in place of the one it opened on.
  @State private var openedInPlace: PhotoGroup.ID?
  @Environment(\.accessibilityReduceMotion) private var reducesMotion

  var body: some View {
    let shown = openedInPlace ?? opened
    ZStack {
      FollowedPhotoGroup(opened: shown, model: model) { photoGroup in
        PhotoGroupDetails(photoGroup: photoGroup, model: model, afterReview: openTheNext(after:))
      }
      .id(shown)
      .transition(reducesMotion ? .opacity : .push(from: .trailing))
    }
  }

  /// Opens the Photo Group that the tab names after the review of the one
  /// identified in its place, with the transition of the screen, or returns
  /// to the list where it names none.
  private func openTheNext(after reviewed: PhotoGroup.ID) {
    guard let next = photoGroupToOpen(reviewed) else {
      returnToTheList()
      return
    }
    withAnimation(.smooth) {
      openedInPlace = next.id
    }
  }
}

/// The Photo Group that a screen opened on, as the model groups it now: of
/// the model's Photo Groups, the one that shares the most Photos with it
/// (`sharingTheMostPhotos(with:)`), so that the screen follows it through a
/// Scan, and shows no Photo that is gone, with the Decision that applies to
/// it, as the User toggles Keep. Where none shares any, it says that the
/// Photo Group is gone. The Photo Group screen and the full-screen view show
/// it alike.
struct FollowedPhotoGroup<Content: View>: View {
  /// The identifiers of the Photos of the Photo Group the screen opened on.
  let opened: PhotoGroup.ID
  let model: LibraryModel
  @ViewBuilder let content: (PhotoGroup) -> Content

  var body: some View {
    if let photoGroup = model.photoGroups.sharingTheMostPhotos(with: opened) {
      content(photoGroup)
    } else {
      ContentUnavailableView(
        "No Longer Similar", systemImage: "square.stack.3d.up.slash",
        description: Text("The photos you opened here are no longer similar to any others."))
    }
  }
}

/// A Photo Group on its screen: its number of Photos in the title, the mark
/// where it changed since the User's Decision, and its Photos large, newest
/// first, two side by side, each with when it was taken, its resolution, a
/// heart where it is a favorite, and its Keep checkmark, marked where the
/// Photo Group keeps it, as its Suggestion's Keepers are until the User
/// decides. A tap on the checkmark toggles Keep, and where the mark stays,
/// an alert says why. A tap on a Photo shows it full-screen
/// (`FullScreenPhotoView`). Below the Photos, Keep All and Done review the
/// Photo Group (`ReviewButtons`).
///
/// Two side by side, each Photo is about as large as its thumbnail shows
/// sharply: a thumbnail is fitted into 512 × 512 pixels
/// (`PixelSize.thumbnailSize`), 384 on the shorter side of a 4 : 3 Photo of
/// an iPhone's camera, which its square here, some 160 points wide, shows at
/// some 480 pixels on an iPhone's screen. One Photo across the screen would
/// scale its thumbnail up twice as far again, to a blur; the full-screen
/// view shows its Original for that.
private struct PhotoGroupDetails: View {
  let photoGroup: PhotoGroup
  let model: LibraryModel
  let afterReview: (PhotoGroup.ID) -> Void
  /// Why the mark of the Photo the User toggled last stayed, while the alert
  /// says so.
  @State private var refusal: KeeperMarkRefusal?
  /// The Photo the full-screen view shows first, while it shows.
  @State private var shownFullScreen: ShownFullScreen?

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
          ForEach(photoGroup.photos) { photo in
            PhotoCell(photo: photo, photoGroup: photoGroup, model: model, refusal: $refusal) {
              shownFullScreen = ShownFullScreen(id: photo.id)
            }
          }
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("Grid")
      } footer: {
        Text(
          "Tap a photo to see it full-screen. Tap its checkmark to keep it, or to stop keeping it."
        )
      }
    }
    .navigationTitle(Text(numberOfPhotosIn: photoGroup))
    .navigationBarTitleDisplayMode(.inline)
    .safeAreaInset(edge: .bottom) {
      ReviewButtons(photoGroup: photoGroup, model: model, afterReview: afterReview)
    }
    .keeperMarkRefusalAlert($refusal)
    .fullScreenCover(item: $shownFullScreen) { shown in
      FullScreenPhotoView(opened: photoGroup.id, showing: shown.id, model: model)
    }
  }

  /// The Photo that the full-screen view shows first.
  private struct ShownFullScreen: Identifiable {
    let id: Photo.ID
  }
}

/// A Photo of the Photo Group screen's grid: its thumbnail, with its Keep
/// checkmark (`KeepToggle`) and the heart of a favorite on it; below, when it
/// was taken, its resolution, and whether it is edited, which the Suggestion
/// ranks first. A tap on its thumbnail runs `showFullScreen`.
private struct PhotoCell: View {
  let photo: Photo
  let photoGroup: PhotoGroup
  let model: LibraryModel
  @Binding var refusal: KeeperMarkRefusal?
  let showFullScreen: () -> Void

  var body: some View {
    VStack(alignment: .leading, spacing: 2) {
      PhotoThumbnail(photo: photo, model: model)
        .aspectRatio(1, contentMode: .fit)
        .onTapGesture(perform: showFullScreen)
        .overlay(alignment: .bottomLeading) {
          if photo.isFavorite {
            FavoriteHeart()
              .font(.title3)
              .padding(8)
              .allowsHitTesting(false)
          }
        }
        .overlay(alignment: .bottomTrailing) {
          KeepToggle(photo: photo.id, photoGroup: photoGroup, model: model, refusal: $refusal)
            .font(.title2)
            .buttonStyle(.borderless)
        }
        .padding(.bottom, 4)
      Text(whenTaken: photo)
        .font(.caption)
        .accessibilityIdentifier("Date")
      Text(resolutionOf: photo)
        .font(.caption)
        .foregroundStyle(.secondary)
        .accessibilityIdentifier("Resolution")
      if photo.isEdited {
        // Not a Label, whose icon a list sets apart in a column of its own.
        HStack(spacing: 4) {
          Image(systemName: "slider.horizontal.3")
            .accessibilityHidden(true)
          Text("Edited")
        }
        .font(.caption)
      }
    }
    .accessibilityElement(children: .contain)
    .accessibilityIdentifier("Grid Photo")
  }
}

/// The buttons below a Photo Group's Photos that review it: Keep All, which
/// keeps every one of its Photos (`LibraryModel.keepAll(_:)`), and Done,
/// which confirms its Keepers as they are marked (`LibraryModel.confirm(_:)`).
/// Once the model holds the review, the tab the screen was opened from
/// decides what follows: the next Photo Group to review, in place of this
/// one, or its list (`PhotoGroupView`). Done is filled with the app's
/// accent, with the label on accent on it (spec 0006, Colors). The UI tests
/// find them by their identifier, "Review", apart from the other buttons
/// named Done, such as the Settings'.
private struct ReviewButtons: View {
  let photoGroup: PhotoGroup
  let model: LibraryModel
  let afterReview: (PhotoGroup.ID) -> Void

  var body: some View {
    HStack(spacing: 12) {
      Button {
        review(with: model.keepAll)
      } label: {
        Text("Keep All")
          .frame(maxWidth: .infinity)
      }
      .buttonStyle(.glass)
      Button {
        review(with: model.confirm)
      } label: {
        Text("Done")
          .frame(maxWidth: .infinity)
      }
      .buttonStyle(.glassProminent, filledWith: .accent)
    }
    .controlSize(.large)
    .padding(.horizontal, 20)
    .padding(.vertical, 8)
    .accessibilityElement(children: .contain)
    .accessibilityIdentifier("Review")
  }

  /// Reviews the Photo Group with the model's function given, and once the
  /// model holds the review, does what follows a review on the tab.
  private func review(with reviewing: @escaping @MainActor (PhotoGroup.ID) async -> Void) {
    let photoGroupID = photoGroup.id
    Task {
      await reviewing(photoGroupID)
      afterReview(photoGroupID)
    }
  }
}
