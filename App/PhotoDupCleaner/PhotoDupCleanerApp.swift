import PhotoDupCleanerCore
import SwiftUI
import UIKit

@main
struct PhotoDupCleanerApp: App {
  @State private var launch: Launch
  @UIApplicationDelegateAdaptor private var delegate: AppDelegate

  init() {
    do {
      _launch = State(
        initialValue: try Launch(
          arguments: ProcessInfo.processInfo.arguments, library: PhotoKitLibrary(),
          continuedTaskScheduler: BackgroundTasksScheduler()))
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
          ReadoutView(model: launch.model) { tabs }
        } else {
          tabs
        }
      #else
        tabs
      #endif
    }
  }

  /// The app's tabs, bound to the model and to the app's life.
  private var tabs: some View {
    PhotoGroupsTabs(model: launch.model)
      // The Photo Groups the store keeps, and then the library check.
      .task { await launch.model.open() }
      .modifier(ModelFollowsTheApp(model: launch.model))
      .modifier(AccessFollowsSettings(model: launch.model))
      #if DEBUG
        .standInAccessDialogs(over: launch.standIns, model: launch.model)
        .standInsFollowTheApp(launch.standIns)
        // For the Stand-ins' question to delete, in the Deletion's sheet.
        .environment(\.standIns, launch.standIns)
        // `--reduce-motion`: the views read Reduce Motion as on, as a UI
        // test cannot turn on iOS's. SwiftUI's `accessibilityReduceMotion`
        // has no setter; its underscored twin is the one it reads it from.
        .transformEnvironment(\._accessibilityReduceMotion) { reducesMotion in
          if launch.reducesMotion { reducesMotion = true }
        }
      #endif
  }
}

/// The app's delegate in UIKit, which sets the app's titles rounded once
/// UIKit has launched it, before its first screen shows
/// (`UINavigationBar.roundTheTitles()`). Set earlier, as the app is made, the
/// appearance of a bar took iOS's blue for the app's tint, in place of its
/// accent color.
private final class AppDelegate: NSObject, UIApplicationDelegate {
  func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil
  ) -> Bool {
    UINavigationBar.roundTheTitles()
    return true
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
/// Library Model, The Scan in the background): leaving the foreground tells
/// the model, which pauses the Scan, or the Check, but for a Scan that goes
/// on in the continued task iOS runs for it
/// (`LibraryModel.leaveTheForeground()`), and each time the scene turns
/// active, the model opens, which it does only on a return to the
/// foreground, where it resumes the paused Scan, has the Scan that went on
/// read the library again, or else checks the library, and after a complete
/// Scan continues the Check (`LibraryModel.open()`); and
/// the screen stays awake while the model asks for it, which it never does
/// for a Check. Leaving the foreground, the app keeps running until the
/// Scan, and the paused Check, have stopped and saved what they analyzed,
/// and the store the settings changed last, the Photo Groups, the Scan
/// outcome and the Photos not analyzed: UIKit grants it some time for that,
/// and a Scan that goes on has its continued task besides, which the model
/// ends once it has stopped.
///
/// A paused Scan lives in the model, in memory: where iOS terminates the app
/// in the background, the store keeps its Scan outcome unfinished, and the
/// next launch resumes it, from the Analyses the paused one saved.
private struct ModelFollowsTheApp: ViewModifier {
  let model: LibraryModel
  @Environment(\.scenePhase) private var scenePhase

  func body(content: Content) -> some View {
    content
      .onChange(of: scenePhase) { _, phase in
        switch phase {
        case .background:
          model.leaveTheForeground()
          // iOS may suspend the app soon after it leaves the foreground.
          keepRunning(while: "Stopping the Scan or the Check, and saving what the screen shows") {
            await model.waitUntilTheScanStops()
            await model.waitUntilTheLibraryCheckStops()
            await model.waitUntilTheSettingsApply()
            await model.waitUntilTheStoreKeepsWhatItShows()
          }
        case .active: Task { await model.open() }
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
