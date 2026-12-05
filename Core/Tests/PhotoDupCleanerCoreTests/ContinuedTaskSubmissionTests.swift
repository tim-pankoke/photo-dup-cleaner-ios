// The tasks iOS runs here are the Stand-in's, which exist in debug builds only.
#if DEBUG
  import PhotoDupCleanerCore
  import Testing

  // iOS answers the submission of a continued task once (spec 0002, The Scan
  // in the background): it runs the task, or refuses it, and the app's
  // adapter tells the submission which.

  @MainActor @Test func aSubmissionThatIOSRunsAnswersWithTheTask() async {
    let submission = ContinuedTaskSubmission()
    let task = StandInContinuedTask()

    submission.iOSRuns(task)

    #expect(await submission.answer === task)
    #expect(task.endings.isEmpty)
  }

  /// The app took the refusal, and so will not end a task that iOS runs
  /// after it.
  @MainActor @Test func aTaskThatIOSRunsAfterItRefusedTheSubmissionEndsAtOnceAsIncomplete() async {
    let submission = ContinuedTaskSubmission()
    let task = StandInContinuedTask()

    submission.iOSRefuses()
    submission.iOSRuns(task)

    #expect(await submission.answer == nil)
    #expect(task.endings == [.incomplete])
  }

  /// As where the request fails once iOS has run its task.
  @MainActor @Test func aRefusalOnceIOSRanTheTaskLeavesTheTaskTheAnswer() async {
    let submission = ContinuedTaskSubmission()
    let task = StandInContinuedTask()

    submission.iOSRuns(task)
    submission.iOSRefuses()

    #expect(await submission.answer === task)
    #expect(task.endings.isEmpty)
  }

  /// iOS runs a task a moment after the app submitted it, while the app
  /// waits for the answer.
  @MainActor @Test(.waitLimit) func theAnswerWaitsUntilIOSAnswers() async {
    let submission = ContinuedTaskSubmission()
    let task = StandInContinuedTask()
    let answering = Task { await submission.answer }
    // Lets the answer start waiting, on the main actor.
    await Task.yield()

    submission.iOSRuns(task)

    #expect(await answering.value === task)
  }
#endif
