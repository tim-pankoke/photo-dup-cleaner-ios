import PhotoDupCleanerCore
import SwiftUI

/// The app's root (spec 0003, The tab bar): a tab bar that always shows two
/// tabs, Similar Photos, with the Photo Groups to review and the Scan
/// (`SimilarPhotosTab`), and Reviewed, with those the User reviewed and the
/// Delete button (`ReviewedTab`). No tab carries a badge. Each tab has a
/// navigation stack of its own (`TabNavigationStack`), so that a Photo Group
/// screen open on one stays open while the User looks at the other.
///
/// Each launch opens on Similar Photos, and only the User changes the tab:
/// with a tap on one, or on "Go to Reviewed" (`SimilarPhotosTab`). The app
/// never switches it by itself, not even after the last review.
struct PhotoGroupsTabs: View {
  let model: LibraryModel
  @State private var selected = PhotoGroupsTab.similarPhotos

  var body: some View {
    TabView(selection: $selected) {
      Tab("Similar Photos", systemImage: "square.stack.3d.up", value: .similarPhotos) {
        SimilarPhotosTab(model: model) { selected = .reviewed }
      }
      Tab("Reviewed", systemImage: "checkmark.circle", value: .reviewed) {
        ReviewedTab(model: model)
      }
    }
  }
}

/// The tabs of the app's tab bar.
enum PhotoGroupsTab: Hashable {
  case similarPhotos
  case reviewed
}

/// A tab's navigation stack, titled as its tab: the tab's list of Photo
/// Groups, given, or under denied or restricted Access the explanation that
/// the app cannot find similar photos (`NoAccessView`), alike on both tabs.
/// Under the title, its navigation bar says how many Photo Groups the list
/// holds, in the tab's words, where it holds any and the app has Access
/// (spec 0004), and nothing otherwise (`numberShown`). The Settings button
/// in its navigation bar opens the Settings (`SettingsView`), before the
/// first Scan too. Beside it, where the tab orders its list and lists at
/// least one Photo Group with Access, the menu "Sort By" chooses the order
/// (`SortByMenu`).
///
/// A tap on a Photo Group of the list opens its Photo Group screen, and once
/// Done or Keep All reviewed the Photo Group there, the stack opens the one
/// that the tab names in place of the screen, or returns to the list where
/// the tab names none (`photoGroupToOpen`).
struct TabNavigationStack<Content: View>: View {
  let title: LocalizedStringKey
  /// How many Photo Groups the list holds.
  let numberOfPhotoGroups: Int
  /// The tab's words for a number of Photo Groups its list holds, one or
  /// more, under the title, such as "12 groups to review".
  let numberInWords: @MainActor (_ numberOfPhotoGroups: Int) -> Text
  let model: LibraryModel
  /// The order of the list, which the menu "Sort By" chooses, where the tab
  /// offers one; nil where it does not.
  let order: Binding<PhotoGroupOrder>?
  /// The Photo Group to open in place of the Photo Group screen once Done
  /// or Keep All there reviewed the one identified, which the tab decides;
  /// nil returns to the list.
  let photoGroupToOpen: @MainActor (_ afterReviewOf: PhotoGroup.ID) -> PhotoGroup?
  @ViewBuilder let content: () -> Content
  /// The Photo Group screen shown over the list, where one is.
  @State private var opened: [PhotoGroup] = []
  @State private var showsSettings = false

  var body: some View {
    NavigationStack(path: $opened) {
      Group {
        if model.isWithoutAccess {
          NoAccessView()
        } else {
          content()
            .navigationDestination(for: PhotoGroup.self) { photoGroup in
              PhotoGroupView(opened: photoGroup.id, model: model) { reviewed in
                opened = photoGroupToOpen(reviewed).map { [$0] } ?? []
              }
            }
        }
      }
      .navigationTitle(title)
      .navigationSubtitle(numberShown)
      .toolbar {
        if let order, listsPhotoGroups {
          ToolbarItem(placement: .topBarTrailing) {
            SortByMenu(order: order)
          }
        }
        ToolbarItem(placement: .topBarTrailing) {
          Button("Settings", systemImage: "gearshape") {
            showsSettings = true
          }
        }
      }
      .sheet(isPresented: $showsSettings) {
        SettingsView(model: model)
      }
    }
  }

  /// The subtitle under the title: how many Photo Groups the list holds, in
  /// the tab's words; or an empty one, which shows nothing, where the list
  /// holds none or the app has no Access (spec 0004).
  private var numberShown: Text {
    guard listsPhotoGroups else { return Text(verbatim: "") }
    return numberInWords(numberOfPhotoGroups)
  }

  /// Whether the list holds at least one Photo Group, and the app has Access,
  /// so that the bar says how many, and offers their order.
  private var listsPhotoGroups: Bool {
    !model.isWithoutAccess && numberOfPhotoGroups > 0
  }
}

/// The Photo Groups given, in a section of a tab's list, each as the link to
/// its Photo Group screen, which holds its `PhotoGroupRow`, under the partial
/// mark where they are of a Scan that stopped before it was done with every
/// Photo (`PartialMark`); nothing where there are none. Each link carries the
/// accessibility identifier "Photo Group", by which the UI tests count the
/// Photo Groups of the tab shown and open them.
struct PhotoGroupsSection: View {
  let photoGroups: [PhotoGroup]
  let model: LibraryModel

  var body: some View {
    if !photoGroups.isEmpty {
      Section {
        ForEach(photoGroups) { photoGroup in
          NavigationLink(value: photoGroup) {
            PhotoGroupRow(photoGroup: photoGroup, model: model)
          }
          .accessibilityIdentifier("Photo Group")
        }
      } header: {
        PartialMark(model: model)
      }
    }
  }
}

/// "Partial: 7 of 12 photos checked", above the Photo Groups of a tab's
/// list, where they are of a Scan that stopped before it was done with every
/// Photo (`LibraryModel.isPartial`); nothing otherwise.
private struct PartialMark: View {
  let model: LibraryModel

  var body: some View {
    if model.isPartial {
      Label {
        Text("Partial: \(Text(photosCheckedOf: model))")
      } icon: {
        Image(systemName: "circle.lefthalf.filled")
      }
      .textCase(nil)
    }
  }
}
