/// What submits the continued task of a Scan that the User started with a
/// tap, in which the Scan goes on once they leave the app (spec 0002, The
/// Scan in the background): iOS's task scheduler in the app, through the
/// app target's adapter, and the Stand-in in tests (ADR 0003).
public protocol ContinuedTaskScheduler: Sendable {
  /// Submits a continued task for the Scan that starts, titled
  /// `ScanProgress.title`, and returns it once iOS runs it; nil where iOS
  /// refuses it, as the simulator does, and as iOS does where it cannot run
  /// it at once. The task requests no GPU, which iOS offers to no iPhone in
  /// the background. A scheduler that learns iOS's answer later than it
  /// submits returns it through a `ContinuedTaskSubmission`, which takes
  /// iOS's first answer alone.
  ///
  /// Once it runs, iOS may end it at any time: as it ends one that seems
  /// stalled, or as the User cancels it in its Live Activity, which iOS does
  /// not tell apart. It then calls `whenIOSEndsIt` on the main actor, once,
  /// and maybe before this call has returned the task.
  @MainActor
  func submit(whenIOSEndsIt: @escaping @MainActor @Sendable () -> Void) async
    -> (any ContinuedTask)?
}

/// A continued task that iOS runs, until the app ends it.
@MainActor
public protocol ContinuedTask: AnyObject, Sendable {
  /// Shows the Scan's progress in the task's Live Activity, as its subtitle,
  /// "3,000 of 8,000", and its bar.
  func show(_ progress: ScanProgress)

  /// Ends the task, as the app does once its Scan has stopped and the store
  /// keeps what it saved, so that iOS may suspend the app: complete where
  /// the Scan is, and otherwise where the User cancelled it or iOS ended the
  /// task. The app ends each task once.
  func end(complete: Bool)
}
