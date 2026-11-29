// The Stand-ins exist in debug builds only, and so do their dialogs.
#if DEBUG
  import PhotoDupCleanerCore
  import SwiftUI
  import UIKit

  extension View {
    /// On the Stand-ins, presents their own alert, picker and page of the app
    /// in Settings for Access over their library, in place of iOS's, which
    /// show the real library alone (ADR 0003). Over the real library, where
    /// `library` is nil, it leaves all three to iOS. The app applies it once,
    /// at its root.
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
  /// their picker, which takes the place of iOS's for every view inside; and
  /// their page of the app in Settings, which every view inside opens with
  /// `UIApplication.openSettingsURLString`.
  ///
  /// Like iOS's, they answer to the library, not to the model: iOS's alert,
  /// picker and Settings talk to PhotoKit, and the model learns what the User
  /// chose from the library alone, as the Access its request returns, the
  /// Access it reads again when the app returns from Settings, and the
  /// Photos the next Scan reads. So the Stand-ins' answer to theirs, and the
  /// model reads the Access again once their page of Settings closes.
  private struct StandInAccessDialogs: ViewModifier {
    let library: InMemoryPhotoLibrary
    let model: LibraryModel
    @State private var picksPhotos = false
    @State private var showsSettings = false

    func body(content: Content) -> some View {
      content
        .environment(\.changeSelectedPhotos, ChangeSelectedPhotosAction { picksPhotos = true })
        .environment(
          \.openURL,
          OpenURLAction { url in
            guard url.absoluteString == UIApplication.openSettingsURLString else {
              return .systemAction
            }
            showsSettings = true
            return .handled
          }
        )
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
        // Closing the page is the app's return from Settings.
        .sheet(
          isPresented: $showsSettings, onDismiss: { model.refreshAccess() },
          content: { StandInSettingsPage(library: library) })
    }
  }

  /// The Stand-ins' page of the app in Settings, in place of iOS's
  /// (Settings → Apps → Photo Dup Cleaner), which changes the real library's
  /// Access: the User chooses the Access of the in-memory library there, as
  /// in iOS's, between the Accesses it offers, and none under restricted
  /// Access.
  struct StandInSettingsPage: View {
    let library: InMemoryPhotoLibrary
    private let choices: [LibraryAccess]
    @State private var access: LibraryAccess
    @Environment(\.dismiss) private var dismiss

    init(library: InMemoryPhotoLibrary) {
      self.library = library
      choices = library.accessesToChooseInSettings
      _access = State(initialValue: library.access)
    }

    var body: some View {
      NavigationStack {
        List {
          Section {
            if access == .restricted {
              Text("Restricted, such as by Screen Time, so you cannot change it here.")
            }
            ForEach(choices, id: \.self) { choice in
              CheckmarkRow(title(of: choice), isSelected: choice == access) {
                library.changeAccess(to: choice)
                access = choice
              }
            }
          } header: {
            Text("Photo Library Access")
          } footer: {
            Text(
              "The Stand-ins’ page of the app in Settings, in place of iOS’s, "
                + "which changes the real library’s Access.")
          }
        }
        .navigationTitle("Photo Dup Cleaner")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
          ToolbarItem(placement: .confirmationAction) {
            Button("Done") { dismiss() }
          }
        }
      }
    }

    /// What iOS's page calls each Access.
    private func title(of choice: LibraryAccess) -> String {
      switch choice {
      case .denied: "None"
      case .limited: "Limited Access"
      case .full: "Full Access"
      // Neither is a choice on iOS's page, nor in `choices`.
      case .notYetAsked: "Not Yet Asked"
      case .restricted: "Restricted"
      }
    }
  }

  /// A row of the Stand-ins' dialogs that the User taps to select it, with a
  /// checkmark while it is selected, as iOS's lists show.
  private struct CheckmarkRow: View {
    let title: String
    let isSelected: Bool
    let select: () -> Void

    init(_ title: String, isSelected: Bool, select: @escaping () -> Void) {
      self.title = title
      self.isSelected = isSelected
      self.select = select
    }

    var body: some View {
      Button(action: select) {
        HStack {
          Text(title)
          Spacer()
          if isSelected {
            Image(systemName: "checkmark")
          }
        }
      }
      .accessibilityLabel(title)
      .accessibilityAddTraits(isSelected ? .isSelected : [])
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
              CheckmarkRow(photo.id, isSelected: isSelected) {
                if isSelected { selected.remove(photo.id) } else { selected.insert(photo.id) }
              }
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
