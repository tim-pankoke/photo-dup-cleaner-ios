import Observation

/// Every value that something observable reads as, such as the Library
/// Model's Photo Groups: the one it reads as now, and each it reads as after
/// a change since, read on the main actor once the change is done. So a test
/// sees a value that the model publishes and replaces before the test looks
/// again.
///
/// A change is recorded by a task of its own on the main actor, which may run
/// after the test has already gone on, as from `waitUntilTheSettingsApply()`.
/// So a test reads the values through `values(once:)`, never `values` right
/// after the change.
@MainActor
final class Recording<Value> {
  /// The values, the first first.
  private(set) var values: [Value] = []
  private let read: @MainActor () -> Value

  init(of read: @escaping @MainActor () -> Value) {
    self.read = read
    record()
  }

  /// The values, once there are `count` of them, or as they are after
  /// `timeout`, for the test to find too few.
  func values(once count: Int, timeout: Duration = .seconds(10)) async -> [Value] {
    let deadline = ContinuousClock.now + timeout
    while values.count < count, ContinuousClock.now < deadline {
      try? await Task.sleep(for: .milliseconds(10))
    }
    return values
  }

  /// Records the value as it is, and records it again after its next change.
  private func record() {
    let value = withObservationTracking {
      read()
    } onChange: { [weak self] in
      // Called before the change: the value is read once it is done.
      Task { @MainActor in self?.record() }
    }
    values.append(value)
  }
}
