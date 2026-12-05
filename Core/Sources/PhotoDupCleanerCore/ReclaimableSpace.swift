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

extension Photo {
  /// The size in bytes of a Photo whose resources, such as its original, its
  /// edited version and the video of a Live Photo, take the sizes given, nil
  /// for one the library does not know: their sum, where it knows every one,
  /// and otherwise nil, as for a Photo of no resource (spec 0002, Deletion).
  /// The PhotoKit adapter hands it out from iOS 27 on
  /// (`PhotoLibrary.sizes(of:)`).
  public static func size(ofResources sizes: [Int?]) -> Int? {
    guard !sizes.isEmpty else { return nil }
    var sum = 0
    for size in sizes {
      guard let size else { return nil }
      sum += size
    }
    return sum
  }
}
