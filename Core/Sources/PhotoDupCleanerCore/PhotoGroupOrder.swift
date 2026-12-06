/// The order of the Photo Groups to review, which the User chooses in the
/// menu "Sort By" of the Similar Photos tab (spec 0005, The order in the
/// Library Model).
public enum PhotoGroupOrder: String, Sendable, Hashable, CaseIterable {
  /// Newest first by their newest Photo: the order before the User chooses
  /// another.
  case newest
  /// The most Photos first, by how many each holds, its size, and of those
  /// that hold as many, newest first by their newest Photo.
  case mostPhotos

  /// The Photo Groups given, newest first by their newest Photo, as the
  /// Library Model holds them, in this order: under Newest, as given; under
  /// Most Photos, those that hold the most Photos first, and of those that
  /// hold as many, in the order given.
  func ordered(_ newestFirst: [PhotoGroup]) -> [PhotoGroup] {
    switch self {
    case .newest:
      return newestFirst
    case .mostPhotos:
      // By their positions where they hold as many, since a sort need not
      // keep the order of those it finds equal.
      return newestFirst.enumerated().sorted { first, second in
        let (firstSize, secondSize) = (first.element.photos.count, second.element.photos.count)
        return firstSize == secondSize ? first.offset < second.offset : firstSize > secondSize
      }.map(\.element)
    }
  }
}

/// Where the Library Model keeps the order, beside the settings and not in
/// them, so that it outlives the app and a reset of the settings leaves it
/// (spec 0005, The order in the Library Model).
public protocol PhotoGroupOrderStore: Sendable {
  /// The order kept; Newest where none is, as before the User first chose
  /// one, and in a store of a version that kept none.
  func photoGroupOrder() async throws -> PhotoGroupOrder

  /// Keeps the order, in place of the one kept before.
  func save(_ order: PhotoGroupOrder) async throws
}
