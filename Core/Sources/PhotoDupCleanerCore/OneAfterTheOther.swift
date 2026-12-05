/// Work that runs one after the other on the main actor, each once the one
/// started before it has ended, as the Library Model saves to its store and
/// checks the library, so that of two that save the same, the store keeps the
/// later.
@MainActor
struct OneAfterTheOther {
  /// The task of the work started last, which ends after every one started
  /// before it; nil before the first.
  private(set) var last: Task<Void, Never>?

  /// Starts the work given once the work started last has ended, and
  /// returns its task.
  @discardableResult
  mutating func then(_ work: @escaping @MainActor () async -> Void) -> Task<Void, Never> {
    let earlier = last
    let task = Task {
      await earlier?.value
      await work()
    }
    last = task
    return task
  }
}
