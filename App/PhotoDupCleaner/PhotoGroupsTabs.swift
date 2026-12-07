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
/// never switches it by itself, not even after the last review. Each change
/// tells the model, before the other tab shows, that the User leaves the tab
/// shown (`LibraryModel.leaveTheTab()`), so that the burst of the
/// Celebration of the last review that has yet to play shows still on the
/// Similar Photos tab's next visit.
///
/// Each review the model makes gives a success haptic
/// (`LibraryModel.reviewsMade`, spec 0006, Reviewing): by Done or Keep All
/// on a Photo Group screen, opened from either tab, or by a swipe on a row
/// of the Similar Photos tab, whose rows alone have swipes (`ReviewSwipes`).
/// It plays through SwiftUI's sensory feedback, which follows iOS's System
/// Haptics setting and stays under Reduce Motion. A review the model does
/// not make gives none.
struct PhotoGroupsTabs: View {
  let model: LibraryModel
  @State private var selected = PhotoGroupsTab.similarPhotos

  var body: some View {
    TabView(selection: selection) {
      Tab("Similar Photos", systemImage: "square.stack.3d.up", value: .similarPhotos) {
        SimilarPhotosTab(model: model) { show(.reviewed) }
      }
      Tab("Reviewed", systemImage: "checkmark.circle", value: .reviewed) {
        ReviewedTab(model: model)
      }
    }
    .sensoryFeedback(.success, trigger: model.reviewsMade)
  }

  /// The tab shown, which a tap in the tab bar changes through `show(_:)`.
  private var selection: Binding<PhotoGroupsTab> {
    Binding(get: { selected }, set: { show($0) })
  }

  /// Shows the tab given, where another shows, as the User chooses it, and
  /// first tells the model that the User leaves the tab shown.
  private func show(_ tab: PhotoGroupsTab) {
    guard tab != selected else { return }
    model.leaveTheTab()
    selected = tab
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
/// Done or Keep All reviewed the Photo Group there, the screen shows the one
/// that the tab names in its place, which slides in from the trailing edge,
/// or fades in under Reduce Motion (`PhotoGroupView`), or the stack returns
/// to the list where the tab names none (`photoGroupToOpen`).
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
  /// The Photo Group that the Photo Group screen shows in place of the one
  /// identified once Done or Keep All there reviewed it, which the tab
  /// decides; nil returns to the list.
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
              PhotoGroupView(
                opened: photoGroup.id, model: model, photoGroupToOpen: photoGroupToOpen
              ) {
                opened = []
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
  ///
  /// It changes without rolling to its new number (spec 0006, Reviewing):
  /// the navigation bar takes it as text, which no transition reaches, and
  /// its toolbar placements for a view of the app's own under the title,
  /// `.subtitle` and `.largeSubtitle`, take a still copy of the view each
  /// time the toolbar changes, so that SwiftUI's numeric text transition
  /// never plays there either.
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
/// Photo Groups of the tab shown and open them. Where the tab asks for them,
/// as the Similar Photos tab alone does, a swipe on a row reviews its Photo
/// Group (`ReviewSwipes`); the row is the same view on both tabs.
struct PhotoGroupsSection: View {
  let photoGroups: [PhotoGroup]
  let model: LibraryModel
  /// Whether a swipe on a row reviews its Photo Group, with Done or Keep
  /// All (`ReviewSwipes`): on the Similar Photos tab, and not on the
  /// Reviewed tab, whose rows have no swipe (spec 0005, The swipe).
  var reviewsBySwipe = false

  var body: some View {
    if !photoGroups.isEmpty {
      Section {
        ForEach(photoGroups) { photoGroup in
          let link = NavigationLink(value: photoGroup) {
            PhotoGroupRow(photoGroup: photoGroup, model: model)
          }
          .accessibilityIdentifier("Photo Group")
          if reviewsBySwipe {
            link.modifier(ReviewSwipes(photoGroupID: photoGroup.id, model: model))
          } else {
            link
          }
        }
      } header: {
        PartialMark(model: model)
      }
    }
  }
}

/// The swipes on a row of the Similar Photos tab that review its Photo
/// Group without opening it (spec 0005, The swipe), each as its button on
/// the Photo Group screen does (`ReviewButtons`): to the left, "Done" at the
/// row's trailing edge, which confirms the Keepers the row shows, its
/// Suggestion's or the User's Decision (`LibraryModel.confirm(_:)`); to the
/// right, "Keep All" at its leading edge, which keeps all its Photos
/// (`LibraryModel.keepAll(_:)`). A full swipe acts at once; a shorter one
/// reveals the button, which acts on a tap. Once the model holds the review,
/// the Photo Group leaves the list for the Reviewed tab; nothing is deleted
/// before the Delete button there, its summary and iOS's own question.
/// Done is filled with the app's accent, with its checkmark in the label on
/// accent (`FilledSwipeAction`), and Keep All in iOS's gray (spec 0006,
/// Colors). VoiceOver offers both as actions of the row, as SwiftUI does for
/// swipe actions.
private struct ReviewSwipes: ViewModifier {
  /// The Photo Group the row shows.
  let photoGroupID: PhotoGroup.ID
  let model: LibraryModel

  func body(content: Content) -> some View {
    content
      .swipeActions(edge: .trailing, allowsFullSwipe: true) {
        FilledSwipeAction(title: "Done", systemImage: "checkmark", fill: .accent) {
          Task { await model.confirm(photoGroupID) }
        }
      }
      .swipeActions(edge: .leading, allowsFullSwipe: true) {
        Button("Keep All", systemImage: "photo.stack") {
          Task { await model.keepAll(photoGroupID) }
        }
        .tint(.gray)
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
