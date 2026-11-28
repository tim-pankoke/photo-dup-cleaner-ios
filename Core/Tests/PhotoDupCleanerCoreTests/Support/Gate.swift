import Synchronization

/// Lets the first few tasks that pass it through, and holds back every later
/// one until the test lets them go, so that the test can look at a Scan
/// mid-way.
final class Gate: Sendable {
  private struct State {
    var passed = 0
    var letThrough: Int
    var held: [CheckedContinuation<Void, Never>] = []
  }

  private let state: Mutex<State>

  /// Lets the first `letThrough` tasks pass at once.
  init(letThrough: Int) {
    state = Mutex(State(letThrough: letThrough))
  }

  /// Returns at once for the first tasks and for every task once the test
  /// has let them go; holds back the others until then.
  func pass() async {
    let isHeld = state.withLock { state in
      state.passed += 1
      return state.passed > state.letThrough
    }
    guard isHeld else { return }
    await withCheckedContinuation { continuation in
      let goesOn = state.withLock { state in
        if state.letThrough == .max { return true }
        state.held.append(continuation)
        return false
      }
      if goesOn { continuation.resume() }
    }
  }

  /// Lets every task held back, and every later one, pass.
  func letGo() {
    let held = state.withLock { state in
      state.letThrough = .max
      defer { state.held = [] }
      return state.held
    }
    for continuation in held {
      continuation.resume()
    }
  }
}
