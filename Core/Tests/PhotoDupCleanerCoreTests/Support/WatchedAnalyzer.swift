#if DEBUG
  import CoreGraphics
  import Foundation
  import PhotoDupCleanerCore
  import Synchronization

  /// The Stand-in analyzer, watched by a test: it tells how often it was
  /// asked to analyze, how many analyses ran at once and on which thread, and
  /// it can hold back every analysis after the first few until the test lets
  /// them go, or the Scan stops, so that the test can look at a Scan mid-way.
  final class WatchedAnalyzer: PhotoAnalyzer {
    private struct Watch {
      var calls = 0
      var finished = 0
      var running = 0
      var mostAtOnce = 0
      var onTheMainThread = 0
    }

    private let watch = Mutex(Watch())
    private let gate: Gate
    private let duration: Duration

    /// Lets the first `letThrough` analyses finish, and each one take
    /// `duration` at least. Where it is `holdingThroughAStop`, the analyses
    /// held back stay held when the Scan stops, until the test lets them go.
    init(letThrough: Int = .max, duration: Duration = .zero, holdingThroughAStop: Bool = false) {
      gate = Gate(letThrough: letThrough, holdsCancelledTasks: holdingThroughAStop)
      self.duration = duration
    }

    /// How many thumbnails it was asked to analyze, held back or not.
    var calls: Int { watch.withLock { $0.calls } }

    /// How many analyses it finished, with findings.
    var finished: Int { watch.withLock { $0.finished } }

    /// The most analyses that ran at the same time.
    var mostAtOnce: Int { watch.withLock { $0.mostAtOnce } }

    var analysesOnTheMainThread: Int { watch.withLock { $0.onTheMainThread } }

    /// Lets one more analysis finish: the first one held back, or else the
    /// next to come.
    func letOneMoreThrough() {
      gate.letOneMoreThrough()
    }

    /// Lets every analysis held back, and every later one, finish.
    func letGo() {
      gate.letGo()
    }

    func analyze(_ thumbnail: CGImage) async throws -> Analysis.Findings {
      let onTheMainThread = isOnTheMainThread()
      watch.withLock { watch in
        watch.calls += 1
        watch.running += 1
        watch.mostAtOnce = max(watch.mostAtOnce, watch.running)
        watch.onTheMainThread += onTheMainThread ? 1 : 0
      }
      defer { watch.withLock { $0.running -= 1 } }
      await gate.pass()
      try await Task.sleep(for: duration)
      let findings = try await StandInAnalyzer().analyze(thumbnail)
      watch.withLock { $0.finished += 1 }
      return findings
    }

    /// Synchronous, since `Thread.isMainThread` is unavailable in an async
    /// context; it tells the thread of its caller.
    private func isOnTheMainThread() -> Bool {
      Thread.isMainThread
    }
  }
#endif
