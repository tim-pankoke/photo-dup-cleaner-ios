// The Stand-ins exist in debug builds only, and so do their dialogs.
#if DEBUG
  import PhotoDupCleanerCore
  import SwiftUI

  extension View {
    /// On the Stand-ins, presents their own alert and picker for Access over
    /// their library, in place of iOS's, which show the real library alone
    /// (ADR 0003). Over the real library, where `library` is nil, it leaves
    /// both to iOS. The app applies it once, at its root.
    @ViewBuilder
    func standInAccessDialogs(over library: InMemoryPhotoLibrary?, model: LibraryModel)
      -> some View
    {
      if let library {
        modifier(StandInAccessDialogs(library: library, model: model))
      } else {
        self
      }
    }
  }

  /// The Stand-ins' alert that asks the User for full Access, with iOS's
  /// choices and the purpose string of the app's Info.plist, as iOS's shows;
  /// and their picker, which takes the place of iOS's for every view inside.
  ///
  /// Like iOS's, they answer to the library, not to the model: iOS's alert
  /// and picker talk to PhotoKit, and the model learns what the User chose
  /// from the library alone, as the Access its request returns and the
  /// Photos the next Scan reads. So the Stand-ins' answer to theirs.
  private struct StandInAccessDialogs: ViewModifier {
    let library: InMemoryPhotoLibrary
    let model: LibraryModel
    @State private var picksPhotos = false

    func body(content: Content) -> some View {
      content
        .environment(\.changeSelectedPhotos, ChangeSelectedPhotosAction { picksPhotos = true })
        .alert(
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
        .sheet(isPresented: $picksPhotos) {
          StandInPicker(library: library)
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
