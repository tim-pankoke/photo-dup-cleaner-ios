import Synchronization

/// Lets the first few tasks that pass it through, and holds back every later
/// one until the test lets them go, so that the test can look at a Scan
/// mid-way. A task held back that is cancelled goes on at once, as a stopped
/// Scan's thumbnails and analyses do.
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

  /// Lets the first `letThrough` tasks pass at once.
  init(letThrough: Int) {
    state = Mutex(State(letThrough: letThrough))
  }

  /// Returns at once for the first tasks, for every task once the test has
  /// let them go, and for a task that is cancelled; holds back the others
  /// until then.
  func pass() async {
    let turn: Int? = state.withLock { state in
      state.passed += 1
      return state.passed > state.letThrough ? state.passed : nil
    }
    guard let turn else { return }
    await withTaskCancellationHandler {
      await withCheckedContinuation { continuation in
        let goesOn = state.withLock { state in
          if state.letThrough == .max || state.cancelled.contains(turn) { return true }
          state.held[turn] = continuation
          return false
        }
        if goesOn { continuation.resume() }
      }
    } onCancel: {
      let held = state.withLock { state in
        state.cancelled.insert(turn)
        return state.held.removeValue(forKey: turn)
      }
      held?.resume()
    }
  }

  /// Lets one more task pass: the first one held back, or else the next to
  /// come.
  func letOneMoreThrough() {
    let held = state.withLock { state in
      // Once the test let them go, every task passes already.
      guard state.letThrough < .max else { return nil as CheckedContinuation<Void, Never>? }
      state.letThrough += 1
      return state.held.keys.min().flatMap { state.held.removeValue(forKey: $0) }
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
