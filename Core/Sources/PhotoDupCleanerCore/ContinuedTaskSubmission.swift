/// The submission of a continued task to iOS, as a `ContinuedTaskScheduler`
/// makes it (spec 0002, The Scan in the background): the scheduler tells it
/// iOS's answer as iOS gives it, and returns its `answer`. iOS answers once:
/// it runs the task, or refuses it, and only its first answer counts.
@MainActor
public final class ContinuedTaskSubmission {
  /// iOS's answer, once it came: the task, or none.
  private var answered: (any ContinuedTask)??
  /// Those that wait for the answer.
  private var waiting: [CheckedContinuation<(any ContinuedTask)?, Never>] = []

  public init() {}

  /// iOS's answer: the task where iOS runs it, and none where it refused it.
  /// It waits until iOS has answered.
  public var answer: (any ContinuedTask)? {
    get async {
      if let answered { return answered }
      return await withCheckedContinuation { waiting.append($0) }
    }
  }

  /// iOS runs the task, which is the answer, unless iOS answered before: the
  /// app took that answer, and would not end a task that iOS runs after it,
  /// which so ends at once, incomplete.
  public func iOSRuns(_ task: any ContinuedTask) {
    guard answered == nil else {
      task.end(complete: false)
      return
    }
    give(task)
  }

  /// iOS refuses the task: the answer is none, unless iOS ran it before.
  public func iOSRefuses() {
    guard answered == nil else { return }
    give(nil)
  }

  private func give(_ answer: (any ContinuedTask)?) {
    answered = .some(answer)
    for submitter in waiting {
      submitter.resume(returning: answer)
    }
    waiting = []
  }
}
