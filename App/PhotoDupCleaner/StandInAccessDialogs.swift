// The Stand-ins exist in debug builds only, and so do their dialogs.
#if DEBUG
  import PhotoDupCleanerCore
  import SwiftUI

  extension View {
    /// Presents the Stand-ins' alert while the model asks for Access to
    /// their library, in place of iOS's, which answers for the real library
    /// alone (ADR 0003). Over the real library, iOS presents its own.
    func standInAccessAlert(model: LibraryModel) -> some View {
      modifier(StandInAccessAlert(model: model))
    }
  }

  /// The Stand-ins' alert that asks the User for full Access, with iOS's
  /// choices and the purpose string of the app's Info.plist, as iOS's shows.
  private struct StandInAccessAlert: ViewModifier {
    let model: LibraryModel

    func body(content: Content) -> some View {
      if case .standIn(let library) = model.accessDialogs {
        content.alert(
          "Stand-in: “Photo Dup Cleaner” Would Like to Access Your Photos",
          // The answer ends the request, and with it the alert.
          isPresented: Binding(get: { model.isAskingForAccess }, set: { _ in })
        ) {
          Button("Limit Access…") { library.answer(.limited) }
          Button("Allow Full Access") { library.answer(.full) }
          Button("Don’t Allow", role: .cancel) { library.answer(.denied) }
        } message: {
          Text(
            Bundle.main.object(forInfoDictionaryKey: "NSPhotoLibraryUsageDescription") as? String
              ?? "")
        }
      } else {
        content
      }
    }
  }

  /// The Stand-ins' picker, in place of iOS's, which shows the real library:
  /// it lists the Photos of the in-memory library, and the User selects
  /// those that a Scan under limited Access reads.
  struct StandInPicker: View {
    let library: InMemoryPhotoLibrary
    @State private var selected: Set<Photo.ID>
    @Environment(\.dismiss) private var dismiss

    init(library: InMemoryPhotoLibrary) {
      self.library = library
      _selected = State(initialValue: library.selectedPhotoIDs)
    }

    var body: some View {
      NavigationStack {
        List {
          Section {
            ForEach(library.photosToPickFrom) { photo in
              let isSelected = selected.contains(photo.id)
              Button {
                if isSelected { selected.remove(photo.id) } else { selected.insert(photo.id) }
              } label: {
                HStack {
                  Text(photo.id)
                  Spacer()
                  if isSelected {
                    Image(systemName: "checkmark")
                  }
                }
              }
              .accessibilityLabel(photo.id)
              .accessibilityAddTraits(isSelected ? .isSelected : [])
            }
          } footer: {
            Text("The Stand-ins’ picker, in place of iOS’s, which shows the real library.")
          }
        }
        .navigationTitle("Select Photos")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
          ToolbarItem(placement: .confirmationAction) {
            Button("Done") {
              library.select(selected)
              dismiss()
            }
          }
        }
      }
    }
  }
#endif
