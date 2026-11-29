import PhotoDupCleanerCore
import SwiftUI
import UIKit

@main
struct PhotoDupCleanerApp: App {
  @State private var model: LibraryModel

  init() {
    do {
      _model = State(
        initialValue: try LibraryModel.launching(arguments: ProcessInfo.processInfo.arguments))
    } catch {
      // Without its store the app has nothing to show, and a UI test that
      // names an unknown Fixture learns it at once.
      fatalError("Photo Dup Cleaner cannot start: \(error)")
    }
  }

  var body: some Scene {
    WindowGroup {
      ClustersView(model: model)
        .modifier(ScanFollowsTheApp(model: model))
    }
  }
}

/// Binds the Scan to the app's life (spec 0001, The Scan): leaving the
/// foreground pauses it and returning resumes it, and the screen stays awake
/// while the model asks for it.
private struct ScanFollowsTheApp: ViewModifier {
  let model: LibraryModel
  @Environment(\.scenePhase) private var scenePhase

  func body(content: Content) -> some View {
    content
      .onChange(of: scenePhase) { _, phase in
        switch phase {
        case .background: model.pause()
        case .active: Task { await model.resume() }
        default: break
        }
      }
      .onChange(of: model.keepsScreenAwake, initial: true) { _, awake in
        UIApplication.shared.isIdleTimerDisabled = awake
      }
  }
}
