import PhotoDupCleanerCore
import SwiftUI

/// The menu of the orders of a tab's list (spec 0005, The menu): a button in
/// its navigation bar with the system's icon for sorting, which opens a menu
/// titled "Sort By" with "Newest" and "Most Photos", the order chosen marked.
/// A choice orders the list at once.
struct SortByMenu: View {
  @Binding var order: PhotoGroupOrder

  var body: some View {
    Menu {
      Section("Sort By") {
        ForEach(PhotoGroupOrder.allCases, id: \.self) { option in
          Toggle(
            option.name,
            isOn: Binding(get: { order == option }, set: { if $0 { order = option } }))
        }
      }
    } label: {
      Label("Sort By", systemImage: "arrow.up.arrow.down")
    }
  }
}

extension PhotoGroupOrder {
  /// The order's name in the menu "Sort By".
  fileprivate var name: LocalizedStringKey {
    switch self {
    case .newest: "Newest"
    case .mostPhotos: "Most Photos"
    }
  }
}
