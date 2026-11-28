/// Whether the condition comes true within the timeout, checked again and
/// again on the main actor, where the Library Model publishes its state.
@MainActor
func eventually(
  within timeout: Duration = .seconds(10), _ condition: @MainActor () async throws -> Bool
)
  async rethrows -> Bool
{
  let deadline = ContinuousClock.now + timeout
  while ContinuousClock.now < deadline {
    if try await condition() { return true }
    try? await Task.sleep(for: .milliseconds(5))
  }
  return try await condition()
}
