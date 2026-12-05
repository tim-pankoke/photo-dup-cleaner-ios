// The Stand-ins exist in debug builds only, and so does their question.
#if DEBUG
  import PhotoDupCleanerCore
  import SwiftUI

  extension EnvironmentValues {
    /// The Stand-ins' library, where the app runs on them, which the app
    /// puts in the environment at its root (`PhotoDupCleanerApp`), so that
    /// the Deletion's sheet finds it for their question to delete
    /// (`standInQuestionToDelete(model:)`); nil over the real library.
    @Entry var standIns: InMemoryPhotoLibrary?
  }

  extension View {
    /// On the Stand-ins, presents their own question to delete Photos while
    /// the model waits for iOS's answer, in place of iOS's, which deletes
    /// from the real library alone, as iOS asks it: "Delete" allows it, and
    /// "Don't Allow" does not. Like iOS's, it answers to the library, which
    /// then answers the model's request. It shows where their library asks
    /// (`InMemoryPhotoLibrary.showsTheQuestionToDelete`), not where it never
    /// does, as iOS never asks about some Photos. It finds their library in
    /// the environment (`EnvironmentValues.standIns`); over the real
    /// library, which has none there, iOS asks. The Deletion's sheet applies
    /// it, since an alert of a view below a sheet does not show.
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
#endif
