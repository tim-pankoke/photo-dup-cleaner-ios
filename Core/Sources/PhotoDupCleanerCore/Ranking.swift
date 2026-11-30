/// What ranking takes besides a Cluster's Photos and their Analyses (spec
/// 0001, Settings).
public struct RankingSettings: Sendable, Hashable {
  /// The weight of each component in a Photo's score.
  public var weights: Weights
  /// Whether edited Photos rank ahead of every unedited one but the
  /// favorites, as by default. Where they do not, the score ranks them among
  /// the rest.
  public var prefersEditedPhotos: Bool

  public init(weights: Weights = Weights(), prefersEditedPhotos: Bool = true) {
    self.weights = weights
    self.prefersEditedPhotos = prefersEditedPhotos
  }

  /// The weight of each component in a Photo's score, each one of `range`,
  /// from 0 to 1: a value beyond it takes the nearest within it. They need
  /// not sum to 1: a score is divided by the sum of the weights of the
  /// components that count in its Cluster.
  public struct Weights: Sendable, Hashable {
    /// The values a weight can take.
    public static let range: ClosedRange<Double> = 0...1

    public var faceQuality: Double {
      didSet { faceQuality = faceQuality.clamped(to: Self.range) }
    }
    public var sharpness: Double {
      didSet { sharpness = sharpness.clamped(to: Self.range) }
    }
    public var aesthetics: Double {
      didSet { aesthetics = aesthetics.clamped(to: Self.range) }
    }
    public var pixelCount: Double {
      didSet { pixelCount = pixelCount.clamped(to: Self.range) }
    }

    /// The weights given, each within `range`, by default those of spec 0001.
    public init(
      faceQuality: Double = 0.35, sharpness: Double = 0.25, aesthetics: Double = 0.25,
      pixelCount: Double = 0.15
    ) {
      self.faceQuality = faceQuality.clamped(to: Self.range)
      self.sharpness = sharpness.clamped(to: Self.range)
      self.aesthetics = aesthetics.clamped(to: Self.range)
      self.pixelCount = pixelCount.clamped(to: Self.range)
    }

    /// The weight of the component given.
    public subscript(component: Suggestion.Component) -> Double {
      get { self[keyPath: Self.weight(of: component)] }
      set { self[keyPath: Self.weight(of: component)] = newValue }
    }

    /// The weight of the component given, as the key path to it.
    private static func weight(of component: Suggestion.Component) -> WritableKeyPath<
      Weights, Double
    > {
      switch component {
      case .faceQuality: \.faceQuality
      case .sharpness: \.sharpness
      case .aesthetics: \.aesthetics
      case .pixelCount: \.pixelCount
      }
    }
  }
}

/// The app's proposal for one Cluster: its Photos ranked, and which of them
/// are its Keepers (spec 0001, Ranking: the Suggestion).
public struct Suggestion: Sendable, Hashable {
  /// The Cluster's Photos in rank order, the first-ranked first, and so its
  /// Keepers ahead of every other Photo.
  public let rankedPhotos: [RankedPhoto]

  /// The Photos it keeps: every favorite, or, where there is none, the
  /// first-ranked Photo. Its Cluster keeps these unless a Decision applies
  /// (`Cluster.keeps(_:)`), which is what the screens mark with the Keeper
  /// badge.
  public let keepers: Set<Photo.ID>

  /// How close the choice was: the score of the first-ranked Photo minus
  /// that of the second. Below 0 where the favorites, or the edited Photos,
  /// rank a Photo first that scores lower than the second; 0 for fewer than
  /// two Photos.
  public var confidence: Confidence {
    guard rankedPhotos.count > 1 else { return 0 }
    return Confidence(of: rankedPhotos[0].score, over: rankedPhotos[1].score)
  }

  /// What a Photo's score is made of: a component, of which the Photo has a
  /// score of its own from 0 to 1, the higher, the better. It counts in a
  /// Cluster unless its Photos are all equal on it, and face quality only
  /// where every Photo has a face.
  public enum Component: Sendable, Hashable, CaseIterable {
    /// The lowest capture quality of the Photo's faces, as Vision gives it.
    case faceQuality
    /// Its sharpness, divided by the highest of its Cluster.
    case sharpness
    /// Vision's aesthetics score, mapped from -1 through 1 to 0 through 1.
    case aesthetics
    /// Its pixel count, divided by the highest of its Cluster.
    case pixelCount
  }

  /// A Photo of the Cluster, with its place in the ranking. Whether it is a
  /// Keeper is the Suggestion's `keepers`, or its Cluster's `keeps(_:)`
  /// where a Decision applies, and not the Photo's to say.
  public struct RankedPhoto: Sendable, Hashable, Identifiable {
    public let photo: Photo
    /// Its place in rank order, from 1 for the first-ranked.
    public let rank: Int
    /// The weighted sum of its scores of the components that count in its
    /// Cluster, divided by the sum of their weights. 0 where no component
    /// counts, or every weight of those that count is 0.
    public let score: Score
    /// Its score of each component that counts in its Cluster.
    public let components: [Component: Score]

    public var id: Photo.ID {
      photo.id
    }
  }
}

/// Ranks a Cluster's Photos into its Suggestion (spec 0001, Ranking: the
/// Suggestion). It does no I/O.
public enum Ranking {
  /// The Suggestion for a Cluster of the Photos given, each with the
  /// findings of its Analysis, under the settings given.
  ///
  /// The favorites rank first; then, while the settings prefer them, the
  /// edited Photos; then the rest. Among Photos of the same precedence, the
  /// score ranks them, and of two that score the same, the one given first
  /// ranks first. Every favorite is a Keeper, or, where there is none, the
  /// first-ranked Photo.
  ///
  /// A component counts in the Cluster unless every Photo is equal on it,
  /// and face quality only where every Photo has a face. A Photo's score is
  /// the weighted sum of its scores of the components that count, divided by
  /// the sum of their weights, so that the weight of a component that does
  /// not count is spread over the others in proportion to theirs.
  public static func suggestion(for photos: [AnalyzedPhoto], settings: RankingSettings)
    -> Suggestion
  {
    let components = componentsThatCount(in: photos)
    let weightThatCounts = components.keys.map { settings.weights[$0] }.reduce(0, +)
    let scored = photos.indices.map { index in
      let values = components.mapValues { $0[index] }
      let weighted = values.map { settings.weights[$0.key] * $0.value }.reduce(0, +)
      return (
        photo: photos[index].photo, components: values,
        score: weightThatCounts > 0 ? weighted / weightThatCounts : 0
      )
    }
    let ranked = scored.indices.sorted { first, second in
      let (firstPrecedence, secondPrecedence) = (
        precedence(of: scored[first].photo, settings: settings),
        precedence(of: scored[second].photo, settings: settings)
      )
      guard firstPrecedence == secondPrecedence else { return firstPrecedence < secondPrecedence }
      guard scored[first].score == scored[second].score else {
        return scored[first].score > scored[second].score
      }
      return first < second
    }
    let rankedPhotos = ranked.enumerated().map { place, index in
      Suggestion.RankedPhoto(
        photo: scored[index].photo, rank: place + 1, score: Score(scored[index].score),
        components: scored[index].components.mapValues { Score($0) })
    }
    let favorites = Set(photos.map(\.photo).filter(\.isFavorite).map(\.id))
    return Suggestion(
      rankedPhotos: rankedPhotos,
      keepers: favorites.isEmpty ? Set(rankedPhotos.prefix(1).map(\.id)) : favorites)
  }

  /// The score of each Photo, in the order given, of each component that
  /// counts in their Cluster.
  private static func componentsThatCount(in photos: [AnalyzedPhoto])
    -> [Suggestion.Component: [Double]]
  {
    var components: [Suggestion.Component: [Double]] = [
      .sharpness: shareOfTheHighest(photos.map { Double($0.findings.sharpness) }),
      .aesthetics: photos.map { (Double($0.findings.aestheticsScore) + 1) / 2 },
      .pixelCount: shareOfTheHighest(
        photos.map { Double($0.photo.pixelSize.width) * Double($0.photo.pixelSize.height) }),
    ]
    let faceQualities = photos.compactMap { $0.findings.faceCaptureQuality.map(Double.init) }
    if faceQualities.count == photos.count {
      components[.faceQuality] = faceQualities
    }
    return components.filter { Set($0.value).count > 1 }
  }

  /// How far ahead of the score the Photo ranks, the lowest first: 0 for a
  /// favorite; 1 for an edited Photo, while the settings prefer them; 2 for
  /// the rest.
  private static func precedence(of photo: Photo, settings: RankingSettings) -> Int {
    if photo.isFavorite { return 0 }
    if settings.prefersEditedPhotos && photo.isEdited { return 1 }
    return 2
  }

  /// Each value divided by the highest of them; 0 each where the highest is
  /// 0.
  private static func shareOfTheHighest(_ values: [Double]) -> [Double] {
    guard let highest = values.max(), highest > 0 else { return values.map { _ in 0 } }
    return values.map { $0 / highest }
  }
}
