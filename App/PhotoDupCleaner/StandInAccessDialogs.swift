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
  /// choices, and the display name and the purpose string of the app's
  /// Info.plist, as iOS's shows; their picker, which takes the place of iOS's
  /// for every view inside; and their page of the app in Settings, which every
  /// view inside opens with `UIApplication.openSettingsURLString`.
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
        .environment(\.standIns, library)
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
          "Stand-in: “\(Bundle.main.displayName)” Would Like to Access Your Photos",
          // The answer ends the request, and with it the alert.
          isPresented: Binding(get: { model.isAskingForAccess }, set: { _ in })
        ) {
          Button("Limit Access…") { library.answer(.limited) }
          Button("Allow Full Access") { library.answer(.full) }
          Button("Don’t Allow", role: .cancel) { library.answer(.denied) }
        } message: {
          Text(Bundle.main.infoPlistText("NSPhotoLibraryUsageDescription"))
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

  extension EnvironmentValues {
    /// The Stand-ins' library, inside the Stand-ins' dialogs
    /// (`standInAccessDialogs(over:model:)`), where the app runs on them;
    /// nil over the real library.
    @Entry var standIns: InMemoryPhotoLibrary?
  }

  extension View {
    /// On the Stand-ins, presents their own question to delete Photos while
    /// the model waits for iOS's answer, in place of iOS's, which deletes
    /// from the real library alone, as iOS asks it: "Delete" allows it, and
    /// "Don't Allow" does not. Like iOS's, it answers to the library, which
    /// then answers the model's request. It shows where their library asks
    /// (`InMemoryPhotoLibrary.showsTheQuestionToDelete`), not where it never
    /// does, as iOS never asks about some Photos. Over the real library, iOS
    /// asks. The deletion's sheet applies it, since an alert of a view below
    /// a sheet does not show.
    func standInQuestionToDelete(model: LibraryModel) -> some View {
      modifier(StandInQuestionToDelete(model: model))
    }
  }

  private struct StandInQuestionToDelete: ViewModifier {
    let model: LibraryModel
    @Environment(\.standIns) private var library

    func body(content: Content) -> some View {
      content
        .alert(
          title,
          // The answer ends the wait, and with it the question.
          isPresented: Binding(get: { asks }, set: { _ in })
        ) {
          Button("Don’t Allow", role: .cancel) {
            library?.answerTheQuestionToDelete(allowing: false)
          }
          Button("Delete", role: .destructive) {
            library?.answerTheQuestionToDelete(allowing: true)
          }
        } message: {
          Text("The Stand-ins’ question, in place of iOS’s, which deletes from the real library.")
        }
    }

    /// Whether the question shows: while the model waits for the answer of
    /// a library that asks.
    private var asks: Bool {
      guard case .waitingForIOS = model.deletionStep else { return false }
      return library?.showsTheQuestionToDelete == true
    }

    /// The question, which names how many Photos the model asks to delete.
    /// An alert's title shows its text as written, so the count's noun is
    /// inflected here.
    private var title: String {
      guard case .waitingForIOS(let photos, _) = model.deletionStep else { return "" }
      let count = AttributedString(localized: "^[\(photos) photo](inflect: true)")
      return
        "Stand-in: Allow “\(Bundle.main.displayName)” to delete \(String(count.characters))?"
    }
  }

  /// The Stand-ins' page of the app in Settings, in place of iOS's (under
  /// Settings → Apps), which changes the real library's Access: the User
  /// chooses the Access of the in-memory library there, as in iOS's, between
  /// the Accesses it offers, and none under restricted Access.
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
        .navigationTitle(Bundle.main.displayName)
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
