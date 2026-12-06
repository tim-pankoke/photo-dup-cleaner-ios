import PhotoDupCleanerCore
import SwiftUI

/// The Reviewed tab (spec 0003, Reviewed): the Photo Groups the User reviewed,
/// with Done or Keep All, on their screens or by a swipe on their rows of the
/// Similar Photos tab, newest first by their newest Photo, whichever order the
/// User chose for those to review, without the menu "Sort By" (spec 0005),
/// each in the row the Similar Photos tab shows (`PhotoGroupRow`), without its
/// swipes (spec 0005, The swipe), and marked as partial, as the Photo Groups to
/// review are, where they are of a Scan that stopped before it was done with
/// every Photo (`PhotoGroupsSection`). Below them, the Delete button is pinned
/// above the tab bar, outside the list, so that it shows however many there
/// are (`DeleteButtonBar`). The Delete button opens the Deletion's summary and
/// the Deletion (`DeletionView`). Under its title, it says how many Photo
/// Groups it lists, as "3 groups", and nothing where it lists none (spec 0004).
///
/// A tap on a Photo Group opens its Photo Group screen, where the User can
/// change it: its Done and Keep All review it, and return to this list. A
/// toggle of Keep there makes it one to review, which leaves this list for
/// the Similar Photos tab, while its screen stays open.
///
/// Without a reviewed Photo Group, before the first Scan too, it says "No
/// Reviewed Groups", and what shows here; without Access, it explains that
/// the app cannot find similar photos, as the Similar Photos tab does
/// (`TabNavigationStack`).
struct ReviewedTab: View {
  let model: LibraryModel
  /// Whether the Deletion's summary, or the Deletion under way, shows.
  @State private var showsTheDeletion = false

  var body: some View {
    TabNavigationStack(
      title: "Reviewed", numberOfPhotoGroups: model.reviewedPhotoGroups.count,
      numberInWords: Self.numberInWords(_:), model: model, order: nil,
      photoGroupToOpen: Self.noneToOpen(after:)
    ) {
      List {
        PhotoGroupsSection(photoGroups: model.reviewedPhotoGroups, model: model)
      }
      .overlay {
        if model.reviewedPhotoGroups.isEmpty {
          ContentUnavailableView {
            Label("No Reviewed Groups", systemImage: "checkmark.circle")
          } description: {
            Text("Groups you finish with Done or Keep All show here, ready to delete.")
          }
        }
      }
      .safeAreaBar(edge: .bottom) {
        DeleteButtonBar(model: model) {
          showsTheDeletion = true
        }
      }
      .sheet(isPresented: $showsTheDeletion) {
        DeletionView(model: model)
      }
    }
  }

  /// "3 groups": a number of reviewed Photo Groups, one or more, in the
  /// words of the tab, under its title (spec 0004).
  private static func numberInWords(_ numberOfPhotoGroups: Int) -> Text {
    Text("^[\(numberOfPhotoGroups) group](inflect: true)")
  }

  /// No Photo Group opens after a review on this tab, so that the screen
  /// returns to the list.
  private static func noneToOpen(after _: PhotoGroup.ID) -> PhotoGroup? {
    nil
  }
}
