import Accelerate

/// The numbers an analyzer derives from a Photo's thumbnail, so that two
/// Photos that show the same thing lie close together.
public struct FeaturePrint: Sendable, Hashable {
  public let numbers: [Float]

  public init(_ numbers: [Float]) {
    self.numbers = numbers
  }

  /// The squared Euclidean distance, the scale of Vision's
  /// `FeaturePrintObservation.distance(to:)` (ADR 0003), on which every
  /// threshold lies. Both feature prints hold as many numbers.
  public func distance(to other: FeaturePrint) -> Float {
    vDSP.distanceSquared(numbers, other.numbers)
  }
}
