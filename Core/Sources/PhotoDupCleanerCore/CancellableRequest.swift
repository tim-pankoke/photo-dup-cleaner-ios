import Synchronization

/// Asks an API that answers through a callback, such as PhotoKit's image
/// manager, and returns what it delivers. `start` starts the request: it
/// hands the API `end`, through which the API delivers its value or its
/// error, and returns the request's identifier. `cancel` cancels the request
/// of that identifier.
///
/// The request ends once, with what the API delivers first; a later delivery
/// changes nothing. Once its task is cancelled, it throws `CancellationError`
/// at once, since the API may then deliver nothing at all, as PhotoKit's
/// image manager may not (`App/PhotoDupCleaner/PhotoKitLibrary.swift`), and
/// the API cancels the request. A request whose task is cancelled before it
/// starts never starts; one cancelled while it starts, before the API has
/// handed out its identifier, the API cancels once it has.
///
/// `start` runs in the caller's isolation, as the caller's own code would.
public nonisolated(nonsending) func withCancellableRequest<
  Value: Sendable, RequestID: Sendable
>(
  start: (_ end: @escaping @Sendable (Result<Value, any Error>) -> Void) -> RequestID,
  cancel: @escaping @Sendable (RequestID) -> Void
) async throws -> Value {
  let request = CancellableRequest<Value, RequestID>()
  return try await withTaskCancellationHandler {
    try await withCheckedThrowingContinuation { continuation in
      guard request.begin(continuation) else { return }
      let id = start { request.end($0) }
      if request.started(id) { cancel(id) }
    }
  } onCancel: {
    if let id = request.cancelled() { cancel(id) }
  }
}

/// One request of `withCancellableRequest`, which ends once.
private final class CancellableRequest<Value: Sendable, RequestID: Sendable>: Sendable {
  private struct State {
    /// What ends the request, until it has ended.
    var continuation: CheckedContinuation<Value, any Error>?
    /// The request's identifier, once it has started.
    var id: RequestID?
    var isCancelled = false
  }

  private let state = Mutex(State())

  /// Holds what ends the request, and returns whether the request is to
  /// start: where its task is cancelled already, it ends instead.
  func begin(_ continuation: CheckedContinuation<Value, any Error>) -> Bool {
    let isCancelled = state.withLock { state in
      state.continuation = continuation
      return state.isCancelled
    }
    if isCancelled { end(.failure(CancellationError())) }
    return !isCancelled
  }

  /// Holds the identifier of the request, which has started, and returns
  /// whether its task was cancelled meanwhile, before the identifier was
  /// there to cancel it, so that the API is to cancel it now.
  func started(_ id: RequestID) -> Bool {
    state.withLock { state in
      state.id = id
      return state.isCancelled
    }
  }

  /// Ends the request with `CancellationError`, unless it has ended already,
  /// and returns its identifier for the API to cancel it, where it started.
  func cancelled() -> RequestID? {
    let id = state.withLock { state in
      state.isCancelled = true
      return state.id
    }
    end(.failure(CancellationError()))
    return id
  }

  /// Ends the request with the result, unless it has ended already.
  func end(_ result: Result<Value, any Error>) {
    let continuation = state.withLock { state in
      defer { state.continuation = nil }
      return state.continuation
    }
    continuation?.resume(with: result)
  }
}
