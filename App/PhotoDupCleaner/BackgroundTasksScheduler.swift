import BackgroundTasks
import Foundation
import PhotoDupCleanerCore

/// iOS's task scheduler of the BackgroundTasks framework, behind the
/// package's `ContinuedTaskScheduler` (spec 0002, The Scan in the
/// background): it submits the Scan the User started with a tap as a
/// continued processing task, which iOS runs at once or refuses, and whose
/// progress iOS shows in a Live Activity. It requests no GPU, which iOS
/// offers to no iPhone in the background: where Vision would use one, it
/// analyzes on what iOS allows.
///
/// The simulator refuses every task
/// (`docs/research/background-scan-and-deletion.md`), so that only an iPhone
/// runs one (`docs/setup.md`, the User's checklist).
struct BackgroundTasksScheduler: ContinuedTaskScheduler {
  /// The key of the Info.plist that lists the identifiers iOS lets the app
  /// submit, among them `$(PRODUCT_BUNDLE_IDENTIFIER).scan.*`.
  private static let permittedIdentifiersKey = "BGTaskSchedulerPermittedIdentifiers"

  /// Submits the task, and tells the package's submission iOS's answer,
  /// which counts once (`ContinuedTaskSubmission`).
  @MainActor
  func submit(whenIOSEndsIt: @escaping @MainActor @Sendable () -> Void) async
    -> (any ContinuedTask)?
  {
    guard let identifier = Self.newIdentifier() else { return nil }
    let submission = ContinuedTaskSubmission()
    // iOS runs the task on the main queue, so that the app learns of it on
    // the main actor.
    let registered = BGTaskScheduler.shared.register(
      forTaskWithIdentifier: identifier, using: .main
    ) { task in
      guard let task = task as? BGContinuedProcessingTask else {
        task.setTaskCompleted(success: false)
        return
      }
      submission.iOSRuns(RunningContinuedTask(task, whenIOSEndsIt: whenIOSEndsIt))
    }
    guard registered else { return nil }
    do {
      try await Self.submitTheRequest(identifier: identifier)
    } catch {
      // Refused: on the simulator, without room for it, or where iOS cannot
      // run it at once.
      submission.iOSRefuses()
    }
    return await submission.answer
  }

  /// The identifier of a new task: the one the Info.plist permits, with a
  /// new UUID in place of its "*", since iOS lets the app register each
  /// identifier once. Nil where the Info.plist permits none.
  private static func newIdentifier() -> String? {
    guard
      let permitted = Bundle.main.object(forInfoDictionaryKey: permittedIdentifiersKey)
        as? [String],
      let wildcard = permitted.first(where: { $0.hasSuffix(".*") })
    else { return nil }
    return wildcard.dropLast() + UUID().uuidString
  }

  /// Submits the request of a task with the identifier given, off the main
  /// thread, where iOS asks the app to submit it from: one that runs at once,
  /// or else fails, so that a Scan whose task cannot run pauses as the app
  /// leaves, as one does without a task, and is not run by iOS later.
  @concurrent
  private static func submitTheRequest(identifier: String) async throws {
    let request = BGContinuedProcessingTaskRequest(
      identifier: identifier, title: ScanProgress.title, subtitle: "")
    request.strategy = .fail
    if #available(iOS 27, *) {
      try await BGTaskScheduler.shared.submitTaskRequest(request)
    } else {
      try BGTaskScheduler.shared.submit(request)
    }
  }
}

/// A continued processing task that iOS runs, until the app ends it, which it
/// does once (`ContinuedTask`).
@MainActor
private final class RunningContinuedTask: ContinuedTask {
  private let task: BGContinuedProcessingTask

  init(_ task: BGContinuedProcessingTask, whenIOSEndsIt: @escaping @MainActor @Sendable () -> Void)
  {
    self.task = task
    // iOS calls it on a queue of its own, so it is not isolated to the main
    // actor, and hands the end to the app there.
    task.expirationHandler = { @Sendable in
      Task { @MainActor in whenIOSEndsIt() }
    }
  }

  func show(_ progress: ScanProgress) {
    task.progress.totalUnitCount = Int64(progress.photosInLibrary)
    task.progress.completedUnitCount = Int64(progress.photosDone)
    task.updateTitle(ScanProgress.title, subtitle: progress.subtitle())
  }

  func end(complete: Bool) {
    task.setTaskCompleted(success: complete)
  }
}
