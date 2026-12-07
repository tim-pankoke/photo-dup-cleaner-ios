import PhotoDupCleanerCore
import SwiftUI

/// The Keep mark of a Photo: a checkmark in a filled circle of the app's
/// keep green where the Photo stays, as its Photo Group keeps it
/// (`PhotoGroup.keeps(_:)`), and an empty circle where it does not, each with
/// a white ring and a shadow, so that it reads on a white sky and on a dark
/// Photo (spec 0006, The Keep mark). The checkmark is the label on keep,
/// white in light and dark green in dark, where the lighter green would not
/// hold 4.5:1 against white. The Photo Groups list shows it on the thumbnail
/// of each Keeper, the Photo Group screen on every Photo, and the full-screen
/// view on its Keep button, which `KeepToggle` makes of it on both.
///
/// VoiceOver reads it as "Keep", selected where the Photo stays, by which the
/// UI tests find it too (`keepMarkAccessibility(isKept:)`).
struct KeepCheckmark: View {
  let isKept: Bool

  var body: some View {
    Image(systemName: isKept ? "checkmark.circle.fill" : "circle")
      .symbolRenderingMode(.palette)
      // The empty circle has the one layer, white.
      .foregroundStyle(isKept ? Color(.labelOnKeep) : .white, Color(.keep))
      .background(
        Circle().fill(isKept ? AnyShapeStyle(.white) : AnyShapeStyle(.black.opacity(0.25)))
      )
      .shadow(color: .black.opacity(0.3), radius: 1)
      .keepMarkAccessibility(isKept: isKept)
  }
}

/// The button that toggles Keep of a Photo of a Photo Group, as the User does
/// with its checkmark on the Photo Group screen, or in the full-screen view:
/// its Keep mark (`KeepCheckmark`), with the word "Keep" beside it where
/// `showsItsName`, as the full-screen view's bar below the Photo has room
/// for; without it, a margin around the checkmark takes a tap too. In a
/// list, it needs a borderless style, or a tap anywhere on the row would
/// toggle it, and every other button of the row with it. The model saves the
/// User's Decision that the toggle makes (`LibraryModel.toggleKeeper(_:in:)`);
/// where the mark stays, as for a favorite or the Photo Group's last Keeper,
/// it sets `refusal`, which the screen's alert says
/// (`keeperMarkRefusalAlert(_:)`).
struct KeepToggle: View {
  let photo: Photo.ID
  let photoGroup: PhotoGroup
  let model: LibraryModel
  @Binding var refusal: KeeperMarkRefusal?
  var showsItsName = false

  var body: some View {
    let isKept = photoGroup.keeps(photo)
    Button {
      let photoGroupID = photoGroup.id
      Task { refusal = await model.toggleKeeper(photo, in: photoGroupID) }
    } label: {
      if showsItsName {
        Label {
          Text("Keep")
        } icon: {
          KeepCheckmark(isKept: isKept)
        }
        .labelStyle(.titleAndIcon)
      } else {
        // Room around the checkmark takes a tap too, as a finger is wider.
        KeepCheckmark(isKept: isKept)
          .padding(8)
          .contentShape(.rect)
      }
    }
    .keepMarkAccessibility(isKept: isKept)
  }
}

extension View {
  /// How VoiceOver reads a Photo's Keep mark, and how the UI tests find it:
  /// "Keep", selected where the Photo stays (`isKept`). The checkmark alone,
  /// as on the Photo Groups list, and the button that toggles it, as on the
  /// Photo Group screen and in the full-screen view, read alike.
  fileprivate func keepMarkAccessibility(isKept: Bool) -> some View {
    accessibilityLabel("Keep")
      .accessibilityIdentifier("Keep")
      .accessibilityAddTraits(isKept ? .isSelected : [])
  }

  /// Says why the Keep mark of the Photo the User toggled last stayed, in an
  /// alert, while `refusal` holds why; dismissing the alert ends the
  /// refusal.
  func keeperMarkRefusalAlert(_ refusal: Binding<KeeperMarkRefusal?>) -> some View {
    alert(
      refusal.wrappedValue?.title ?? "",
      isPresented: Binding(
        get: { refusal.wrappedValue != nil }, set: { if !$0 { refusal.wrappedValue = nil } }),
      presenting: refusal.wrappedValue, actions: { _ in Button("OK") {} },
      message: { refusal in Text(refusal.message) })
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
