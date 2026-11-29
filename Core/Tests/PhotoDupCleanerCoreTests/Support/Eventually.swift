import Foundation
import Testing

/// Whether the condition comes true, checked again and again on the main
/// actor, where the Library Model publishes its state.
///
/// It sets no deadline of its own, since a busy machine can hold a Scan back
/// for as long as the package's other tests keep its threads: on the CI
/// runner, the Vision analyzer's tests hold them for over twenty seconds. A
/// test that waits with it carries the `waitLimit`, which fails it once the
/// limit passes and cancels it, and the wait then gives up.
@MainActor
func eventually(_ condition: @MainActor () async throws -> Bool) async rethrows -> Bool {
  while true {
    if try await condition() { return true }
    if Task.isCancelled { return false }
    try? await Task.sleep(for: .milliseconds(5))
  }
}

/// Waits until the condition comes true without giving up the main actor, so
/// that the Library Model cannot act meanwhile, as while the main actor is
/// busy with something else, such as the User's tap. Like `eventually`, it
/// gives up once the test's `waitLimit` cancels it.
@MainActor
func holdingTheMainActor(until condition: () -> Bool) {
  while !condition(), !Task.isCancelled {
    usleep(1_000)
  }
}

extension Trait where Self == TimeLimitTrait {
  /// The time limit of a test that waits with `eventually`, for a condition
  /// that never comes true. Two minutes are four times what `swift test`
  /// takes for the whole package on the CI runner.
  static var waitLimit: Self { .timeLimit(.minutes(2)) }
}
