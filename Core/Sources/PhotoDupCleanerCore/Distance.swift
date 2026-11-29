/// How far apart two Photos lie in what they show, as the app measures it
/// from their Analyses: the squared Euclidean distance of their feature
/// prints, 0 for a Photo and its copy. It is the scale of Vision's
/// `FeaturePrintObservation.distance(to:)`, on which every threshold lies;
/// the older Vision API's distances lie on another, and are no Distances
/// (ADR 0003).
public struct Distance: Sendable, Hashable, Comparable, ExpressibleByFloatLiteral,
  ExpressibleByIntegerLiteral
{
  /// The squared Euclidean distance.
  public let value: Float

  public init(_ value: Float) {
    self.value = value
  }

  public init(floatLiteral value: Float) {
    self.init(value)
  }

  public init(integerLiteral value: Int) {
    self.init(Float(value))
  }

  public static func < (lhs: Distance, rhs: Distance) -> Bool {
    lhs.value < rhs.value
  }
}
