import PhotoDupCleanerCore

/// A scheduler of continued tasks for the tests that a release build runs,
/// which holds no Stand-in (`ReleaseBuildTests.swift`): it counts the
/// submissions, so that a test tells which scheduler the app submits to, and
/// refuses every task, as the simulator does.
@MainActor
final class CountingContinuedTaskScheduler: ContinuedTaskScheduler {
  private(set) var submissions = 0

  func submit(whenIOSEndsIt: @escaping @MainActor @Sendable () -> Void) async
    -> (any ContinuedTask)?
  {
    submissions += 1
    return nil
  }
}
