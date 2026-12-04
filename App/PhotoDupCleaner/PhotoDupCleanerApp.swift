import PhotoDupCleanerCore
import SwiftUI
import UIKit

@main
struct PhotoDupCleanerApp: App {
  @State private var launch: Launch

  init() {
    do {
      _launch = State(
        initialValue: try Launch(
          arguments: ProcessInfo.processInfo.arguments, library: PhotoKitLibrary(),
          continuedTasks: BackgroundTasksScheduler()))
    } catch {
      // Without its store the app has nothing to show, and a UI test that
      // names an unknown Fixture learns it at once.
      fatalError("\(Bundle.main.displayName) cannot start: \(error)")
    }
  }

  var body: some Scene {
    WindowGroup {
      // The Readout changes the library, the simulator's, so a debug build
      // for the iPhone holds none (CLAUDE.md, Conventions).
      #if DEBUG && targetEnvironment(simulator)
        if launch.showsTheReadout {
          ReadoutView(model: launch.model) { photoGroupsScreen }
        } else {
          photoGroupsScreen
        }
      #else
        photoGroupsScreen
      #endif
    }
  }

  /// The Photo Groups screen, bound to the model and to the app's life.
  private var photoGroupsScreen: some View {
    PhotoGroupsView(model: launch.model)
      // The Photo Groups the store keeps, and then the library check.
      .task { await launch.model.open() }
      .modifier(ModelFollowsTheApp(model: launch.model))
      .modifier(AccessFollowsSettings(model: launch.model))
      #if DEBUG
        .standInAccessDialogs(over: launch.standIns, model: launch.model)
        .standInsFollowTheApp(launch.standIns)
      #endif
  }
}

/// Reads the Access again whenever the app returns to the foreground, since
/// the User may have changed it in Settings meanwhile, so that the screen
/// shows the Access as it is (spec 0001, Access to the library).
private struct AccessFollowsSettings: ViewModifier {
  let model: LibraryModel
  @Environment(\.scenePhase) private var scenePhase

  func body(content: Content) -> some View {
    content
      .onChange(of: scenePhase) { _, phase in
        if phase == .active { model.refreshAccess() }
      }
  }
}

/// Binds the model to the app's life (spec 0001, The Scan; spec 0002, The
/// Library Model, The Scan in the background): leaving the foreground pauses
/// the Scan, or the Check, but for a Scan that goes on in the continued task
/// iOS runs for it (`LibraryModel.pause()`), and each return to the
/// foreground opens the model again, which resumes the paused Scan, or else
/// checks the library, and after a complete Scan continues the Check
/// (`LibraryModel.open()`); and the screen stays awake while the model asks
/// for it, which it never does for a Check. Leaving the foreground, the app
/// keeps running until the Scan, or Check, has stopped and saved what it
/// analyzed, and the store the settings changed last, the Photo Groups and
/// the Scan's outcome: UIKit grants it some time for that, and a Scan that
/// goes on has its continued task besides, which the model ends once it has
/// stopped.
///
/// A paused Scan lives in the model, in memory: where iOS terminates the app
/// in the background, the store keeps the Scan's outcome unfinished, and the
/// next launch resumes it, from the Analyses the paused one saved.
private struct ModelFollowsTheApp: ViewModifier {
  let model: LibraryModel
  @Environment(\.scenePhase) private var scenePhase
  /// Whether the app left the foreground since it last opened the model, so
  /// that only a return opens it again: at launch, the scene turns active
  /// too, while the launch opens it already.
  @State private var hasLeftTheForeground = false

  func body(content: Content) -> some View {
    content
      .onChange(of: scenePhase) { _, phase in
        switch phase {
        case .background:
          hasLeftTheForeground = true
          model.pause()
          // iOS may suspend the app soon after it leaves the foreground.
          keepRunning(while: "Stopping the Scan or the Check, and saving what the screen shows") {
            await model.waitUntilTheScanStops()
            await model.waitUntilTheSettingsApply()
            await model.waitUntilTheStoreKeepsWhatItShows()
          }
        case .active where hasLeftTheForeground:
          hasLeftTheForeground = false
          Task { await model.open() }
        default: break
        }
      }
      .onChange(of: model.keepsScreenAwake, initial: true) { _, awake in
        UIApplication.shared.isIdleTimerDisabled = awake
      }
  }
}

/// Runs the work, and keeps the app running in the background until it is
/// done, or until iOS ends the time it grants for that.
@MainActor
private func keepRunning(while name: String, _ work: @escaping @MainActor () async -> Void) {
  let backgroundTask = BackgroundTask(name)
  Task {
    await work()
    backgroundTask.end()
  }
}

/// A UIKit background task, which keeps the app running in the background
/// until it ends.
@MainActor
private final class BackgroundTask {
  private var id = UIBackgroundTaskIdentifier.invalid

  init(_ name: String) {
    id = UIApplication.shared.beginBackgroundTask(withName: name) { [weak self] in
      self?.end()
    }
  }

  /// Ends the task, once: when its work is done, or when iOS ends its time.
  func end() {
    guard id != .invalid else { return }
    UIApplication.shared.endBackgroundTask(id)
    id = .invalid
  }
}
