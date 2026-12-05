#if DEBUG
  /// The Stand-in for iOS's scheduler of continued tasks (ADR 0003): it runs
  /// each task submitted, or refuses it, as told, and keeps the tasks it ran,
  /// so that a test sees what the Library Model showed in them and how it
  /// ended them, and ends one as iOS does.
  @MainActor
  public final class StandInContinuedTaskScheduler: ContinuedTaskScheduler {
    /// How iOS answers each submission.
    public enum Answer: Sendable {
      /// iOS runs the task at once.
      case runs
      /// iOS refuses the task, as the simulator does.
      case refuses
      /// iOS runs the task only once the test lets it
      /// (`runTheWaitingTasks()`), as iOS runs it a moment after the app
      /// submitted it.
      case waits
    }

    private let answer: Answer
    /// How many tasks were submitted, run or refused.
    public private(set) var submissions = 0
    /// The tasks iOS ran, in the order submitted.
    public private(set) var tasks: [StandInContinuedTask] = []
    /// The tasks submitted that wait to run, with their submissions.
    private var waiting: [(task: StandInContinuedTask, submission: ContinuedTaskSubmission)] = []

    public init(answer: Answer) {
      self.answer = answer
    }

    public func submit(whenIOSEndsIt: @escaping @MainActor @Sendable () -> Void) async
      -> (any ContinuedTask)?
    {
      submissions += 1
      let task = StandInContinuedTask(whenIOSEndsIt: whenIOSEndsIt)
      switch answer {
      case .refuses:
        return nil
      case .runs:
        tasks.append(task)
        return task
      case .waits:
        let submission = ContinuedTaskSubmission()
        waiting.append((task, submission))
        return await submission.answer
      }
    }

    /// Runs the tasks submitted that wait, as iOS runs a task a moment after
    /// the app submitted it: the app learns of each on the main actor once
    /// the test lets it have it.
    public func runTheWaitingTasks() {
      for (task, submission) in waiting {
        tasks.append(task)
        submission.iOSRuns(task)
      }
      waiting = []
    }
  }

  /// A continued task that the Stand-in runs: it keeps each progress shown,
  /// and each end, and ends as iOS ends one.
  @MainActor
  public final class StandInContinuedTask: ContinuedTask {
    /// How the app ended the task.
    public enum Ending: Sendable, Hashable {
      /// Its Scan was complete.
      case complete
      /// Its Scan stopped before: the User cancelled it, or iOS ended the
      /// task.
      case incomplete
    }

    private let whenIOSEndsIt: @MainActor @Sendable () -> Void
    /// Each progress the app showed, in order.
    public private(set) var shown: [ScanProgress] = []
    /// Each time the app ended the task, how: once, where it ended it.
    public private(set) var endings: [Ending] = []

    /// A task that tells `whenIOSEndsIt` once iOS ends it (`endAsIOSDoes()`).
    public init(whenIOSEndsIt: @escaping @MainActor @Sendable () -> Void = {}) {
      self.whenIOSEndsIt = whenIOSEndsIt
    }

    /// Ends the task as iOS does: as it ends one that seems stalled, or one
    /// the User cancelled in its Live Activity, which it does not tell apart.
    /// It tells the app, which ends the task once its Scan has stopped.
    public func endAsIOSDoes() {
      whenIOSEndsIt()
    }

    public func show(_ progress: ScanProgress) {
      shown.append(progress)
    }

    public func end(complete: Bool) {
      endings.append(complete ? .complete : .incomplete)
    }
  }
#endif
