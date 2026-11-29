import Testing

// The wait of `eventually` ends when the time limit of its test cancels it.

@MainActor @Test(.waitLimit) func aCancelledWaitForAConditionThatNeverComesTrueGivesUp() async {
  let wait = Task { await eventually { false } }

  wait.cancel()

  #expect(await wait.value == false)
}
