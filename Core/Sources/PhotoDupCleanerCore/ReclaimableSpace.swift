/// The Reclaimable Space (GLOSSARY.md) of a deletion, as far as the library
/// knows the sizes of the Photos it deletes (spec 0002, Deletion): what the
/// summary says it frees once Recently Deleted is emptied.
public enum ReclaimableSpace: Sendable, Hashable {
  /// About the bytes given: the library knows the size of every Photo to
  /// delete, and they are their sum.
  case about(bytes: Int)
  /// At least the bytes given: the library does not know the size of some
  /// Photos to delete, and they are the sum of the sizes it knows.
  case atLeast(bytes: Int)
}
