/// The continued task of the Scan that the User started with a tap (spec
/// 0002, The Scan in the background), which the Library Model drives: it
/// submits the task as the Scan starts, keeps it while iOS runs it and the
/// Scan runs, shows the Scan's progress in it, and ends it once the Scan has
/// stopped and the store keeps what the screen shows, so that iOS may suspend
/// the app then.
@MainActor
final class ContinuedTaskOfTheScan {
  /// What submits the task; none where the app has none, and every Scan runs
  /// as one whose task iOS refused.
  private let scheduler: (any ContinuedTaskScheduler)?
  /// The running Scan that the User started with a tap: from when its task
  /// is submitted until it stops.
  private var scan: Task<Bool, Never>?
  /// The task of `scan`, while iOS runs it: from when the model learns that
  /// iOS runs it until the Scan stops, or iOS ends the task.
  private var task: (any ContinuedTask)?
  /// The Scan whose task iOS ended last, which may come before the model
  /// learns that the task runs.
  private var scanWhoseTaskIOSEnded: Task<Bool, Never>?
  /// The running Scan's progress, once it has read the library.
  private var progress: ScanProgress?

  init(scheduler: (any ContinuedTaskScheduler)?) {
    self.scheduler = scheduler
  }

  /// Whether iOS runs the task of the running Scan, which then goes on as
  /// the app leaves the foreground.
  var runs: Bool {
    task != nil
  }

  /// Submits the task of the Scan given, which starts as the User tapped,
  /// so that the Scan goes on in it once they leave the app while iOS runs
  /// it. Where iOS ends the task while the Scan runs in it, it calls
  /// `whenIOSEndsIt`, after which the Scan runs as one without a task. Once
  /// the Scan has stopped and `untilSaved` has returned, it ends the task:
  /// complete where the Scan is.
  func submit(
    for scan: Task<Bool, Never>, whenIOSEndsIt: @escaping @MainActor @Sendable () -> Void,
    untilSaved: @escaping @MainActor @Sendable () async -> Void
  ) {
    self.scan = scan
    guard let scheduler else { return }
    Task {
      guard
        let task = await scheduler.submit(whenIOSEndsIt: {
          self.iOSEnded(theTaskOf: scan, then: whenIOSEndsIt)
        })
      else { return }
      // Not one iOS ended already, nor one of a Scan that stopped.
      if self.scan == scan, scanWhoseTaskIOSEnded != scan {
        self.task = task
        if let progress { task.show(progress) }
      }
      let complete = await scan.value
      await untilSaved()
      task.end(complete: complete)
    }
  }

  /// Shows the running Scan's progress in its task, where iOS runs one: none
  /// before the Scan has read the library.
  func show(_ progress: ScanProgress?) {
    self.progress = progress
    if let progress { task?.show(progress) }
  }

  /// Takes the running Scan as stopped, which goes on in its task no more.
  func scanStopped() {
    scan = nil
    task = nil
    progress = nil
  }

  private func iOSEnded(
    theTaskOf scan: Task<Bool, Never>, then whenIOSEndsIt: @MainActor () -> Void
  ) {
    scanWhoseTaskIOSEnded = scan
    guard self.scan == scan, task != nil else { return }
    task = nil
    whenIOSEndsIt()
  }
}
