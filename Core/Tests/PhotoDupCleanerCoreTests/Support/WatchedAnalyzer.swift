#if DEBUG
  import CoreGraphics
  import Foundation
  import PhotoDupCleanerCore
  import Synchronization

  /// The stand-in analyzer, watched by a test: it tells how many analyses ran
  /// at once and on which thread, and it can hold back every analysis after
  /// the first few until the test lets them go, so that the test can look at a
  /// Scan mid-way.
  final class WatchedAnalyzer: PhotoAnalyzer {
    private struct Watch {
      var started = 0
      var running = 0
      var mostAtOnce = 0
      var onTheMainThread = 0
      var letThrough: Int
      var held: [CheckedContinuation<Void, Never>] = []
    }

    private let watch: Mutex<Watch>
    private let duration: Duration

    /// Lets the first `letThrough` analyses finish, and each one take
    /// `duration` at least.
    init(letThrough: Int = .max, duration: Duration = .zero) {
      watch = Mutex(Watch(letThrough: letThrough))
      self.duration = duration
    }

    /// The most analyses that ran at the same time.
    var mostAtOnce: Int { watch.withLock { $0.mostAtOnce } }

    var analysesOnTheMainThread: Int { watch.withLock { $0.onTheMainThread } }

    /// Lets every analysis held back, and every later one, finish.
    func letGo() {
      let held = watch.withLock { watch in
        watch.letThrough = .max
        defer { watch.held = [] }
        return watch.held
      }
      for continuation in held {
        continuation.resume()
      }
    }

    func analyze(_ thumbnail: CGImage) async throws -> Analysis.Findings {
      let onTheMainThread = isOnTheMainThread()
      let isHeld = watch.withLock { watch in
        watch.started += 1
        watch.running += 1
        watch.mostAtOnce = max(watch.mostAtOnce, watch.running)
        watch.onTheMainThread += onTheMainThread ? 1 : 0
        return watch.started > watch.letThrough
      }
      defer { watch.withLock { $0.running -= 1 } }
      if isHeld {
        await withCheckedContinuation { continuation in
          let goesOn = watch.withLock { watch in
            if watch.letThrough == .max { return true }
            watch.held.append(continuation)
            return false
          }
          if goesOn { continuation.resume() }
        }
      }
      try await Task.sleep(for: duration)
      return try await StandInAnalyzer().analyze(thumbnail)
    }

    /// Synchronous, since `Thread.isMainThread` is unavailable in an async
    /// context; it tells the thread of its caller.
    private func isOnTheMainThread() -> Bool {
      Thread.isMainThread
    }
  }
#endif
