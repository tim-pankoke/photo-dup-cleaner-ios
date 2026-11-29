import Dispatch
import PhotoDupCleanerCore
import Synchronization
import Testing

// A request of an API that answers through a callback, as the PhotoKit
// adapter asks PhotoKit's image manager for an image: the tests' API is the
// closures they hand `withCancellableRequest`, and its requests are numbers.

/// How a request ends: with the API's value, or with what it throws.
private typealias End = @Sendable (Result<String, any Error>) -> Void

@Test func aRequestEndsWithWhatTheAPIDeliversFirst() async throws {
  let value = try await withCancellableRequest { (end: @escaping End) in
    DispatchQueue.global().async {
      end(.success("first"))
      end(.success("second"))
    }
    return 7
  } cancel: { _ in
    Issue.record("A request that was not cancelled was cancelled")
  }

  #expect(value == "first")
}

@Test func aRequestEndsWithTheErrorTheAPIDelivers() async {
  struct Refused: Error {}

  await #expect(throws: Refused.self) {
    try await withCancellableRequest { (end: @escaping End) in
      end(.failure(Refused()))
      return 7
    } cancel: { _ in
      Issue.record("A request that was not cancelled was cancelled")
    }
  }
}

/// As PhotoKit's image manager may deliver nothing once a request is
/// cancelled, or deliver once more that it was: the request ends at once,
/// and what the API delivers after that changes nothing.
@MainActor @Test(.waitLimit)
func aRequestWhoseTaskIsCancelledWhileItWaitsEndsAtOnceAndIsCancelled() async {
  let delivery = Mutex<End?>(nil)
  let cancelled = Mutex<[Int]>([])
  let request = Task {
    try await withCancellableRequest { (end: @escaping End) in
      delivery.withLock { $0 = end }
      return 7
    } cancel: { id in
      cancelled.withLock { $0.append(id) }
      delivery.withLock { $0 }?(.success("delivered after the cancel"))
    }
  }
  #expect(await eventually { delivery.withLock { $0 != nil } })

  request.cancel()

  await #expect(throws: CancellationError.self) { try await request.value }
  #expect(cancelled.withLock { $0 } == [7])
}

@Test func aRequestWhoseTaskIsCancelledBeforeItStartsNeverStarts() async {
  let started = Mutex(false)
  let request = Task {
    withUnsafeCurrentTask { $0?.cancel() }
    return try await withCancellableRequest { (end: @escaping End) in
      started.withLock { $0 = true }
      end(.success("started"))
      return 7
    } cancel: { _ in
      Issue.record("A request that never started was cancelled")
    }
  }

  await #expect(throws: CancellationError.self) { try await request.value }
  #expect(!started.withLock { $0 })
}

/// Cancelled before the API has handed out the request's identifier, the
/// request ends at once, and the API cancels it once it has.
@Test func aRequestWhoseTaskIsCancelledWhileItStartsIsCancelledOnceItHasStarted() async {
  let cancelled = Mutex<[Int]>([])
  let request = Task {
    try await withCancellableRequest { (end: @escaping End) in
      withUnsafeCurrentTask { $0?.cancel() }
      return 7
    } cancel: { id in
      cancelled.withLock { $0.append(id) }
    }
  }

  await #expect(throws: CancellationError.self) { try await request.value }
  #expect(cancelled.withLock { $0 } == [7])
}
