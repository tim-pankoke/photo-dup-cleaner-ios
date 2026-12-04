import Synchronization

/// Lets the first few tasks that pass it through, and holds back every later
/// one until the test lets them go, so that the test can look at a Scan
/// mid-way. A task held back that is cancelled goes on at once, as a stopped
/// Scan's thumbnails and analyses do, unless the gate holds cancelled tasks
/// too, as a thumbnail that comes over the network may not end at once.
final class Gate: Sendable {
  private struct State {
    var passed = 0
    var letThrough: Int
    /// The tasks held back, by the number of their turn.
    var held: [Int: CheckedContinuation<Void, Never>] = [:]
    /// The turns of the tasks cancelled before they were held back.
    var cancelled: Set<Int> = []
  }

  private let state: Mutex<State>
  private let holdsCancelledTasks: Bool

  /// Lets the first `letThrough` tasks pass at once. Where it
  /// `holdsCancelledTasks`, a task held back that is cancelled stays held
  /// until the test lets it go.
  init(letThrough: Int, holdsCancelledTasks: Bool = false) {
    state = Mutex(State(letThrough: letThrough))
    self.holdsCancelledTasks = holdsCancelledTasks
  }

  /// Returns at once for the first tasks, for every task once the test has
  /// let them go, and for a task that is cancelled, unless the gate holds
  /// those; holds back the others until then.
  func pass() async {
    let turn: Int? = state.withLock { state in
      state.passed += 1
      return state.passed > state.letThrough ? state.passed : nil
    }
    guard let turn else { return }
    guard !holdsCancelledTasks else { return await hold(turn) }
    await withTaskCancellationHandler {
      await hold(turn)
    } onCancel: {
      let held = state.withLock { state in
        state.cancelled.insert(turn)
        return state.held.removeValue(forKey: turn)
      }
      held?.resume()
    }
  }

  /// Holds back the task of the turn given, unless the test has let it
  /// through since it came, or it was cancelled.
  private func hold(_ turn: Int) async {
    await withCheckedContinuation { continuation in
      let goesOn = state.withLock { state in
        if turn <= state.letThrough || state.cancelled.contains(turn) { return true }
        state.held[turn] = continuation
        return false
      }
      if goesOn { continuation.resume() }
    }
  }

  /// Whether it holds back a task.
  var isHolding: Bool {
    state.withLock { !$0.held.isEmpty }
  }

  /// Lets one more task pass: the first one held back, or else the next to
  /// come.
  func letOneMoreThrough() {
    let held = state.withLock { state -> CheckedContinuation<Void, Never>? in
      // Once the test let them go, every task passes already.
      guard state.letThrough < .max else { return nil }
      state.letThrough += 1
      return state.held.removeValue(forKey: state.letThrough)
    }
    held?.resume()
  }

  /// Lets every task held back, and every later one, pass.
  func letGo() {
    let held = state.withLock { state in
      state.letThrough = .max
      defer { state.held = [:] }
      return state.held.values
    }
    for continuation in held {
      continuation.resume()
    }
  }
}
