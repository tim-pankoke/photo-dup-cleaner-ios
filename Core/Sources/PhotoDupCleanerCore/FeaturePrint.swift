import Accelerate

/// The numbers an analyzer derives from a Photo's thumbnail, so that two
/// Photos that show the same thing lie close together.
public struct FeaturePrint: Sendable, Hashable {
  public let numbers: [Float]

  public init(_ numbers: [Float]) {
    self.numbers = numbers
  }

  /// The Distance of the two feature prints' Photos: the squared Euclidean
  /// distance of their numbers. Both feature prints hold as many numbers.
  public func distance(to other: FeaturePrint) -> Distance {
    Distance(vDSP.distanceSquared(numbers, other.numbers))
  }
}
