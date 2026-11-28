import PhotoDupCleanerCore
import SwiftUI

@main
struct PhotoDupCleanerApp: App {
  @State private var model: LibraryModel

  init() {
    do {
      _model = State(
        initialValue: try LibraryModel.launching(
          arguments: ProcessInfo.processInfo.arguments, storeDirectory: .applicationSupportDirectory
        ))
    } catch {
      // Without its store the app has nothing to show, and a UI test that
      // names an unknown fixture learns it at once.
      fatalError("Photo Dup Cleaner cannot start: \(error)")
    }
  }

  var body: some Scene {
    WindowGroup {
      ClustersView(model: model)
    }
  }
}
