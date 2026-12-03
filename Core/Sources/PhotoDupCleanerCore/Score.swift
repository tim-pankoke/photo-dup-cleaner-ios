/// How well a Photo does against the other Photos of its Photo Group, from 0
/// to 1, the higher, the better: on the components that count in the
/// Photo Group together, its score, and on each of them alone, its score of
/// that component (`Ranking`).
public struct Score: Sendable, Hashable, Comparable, ExpressibleByFloatLiteral,
  ExpressibleByIntegerLiteral
{
  /// From 0 to 1.
  public let value: Double

  public init(_ value: Double) {
    self.value = value
  }

  public init(floatLiteral value: Double) {
    self.init(value)
  }

  public init(integerLiteral value: Int) {
    self.init(Double(value))
  }

  public static func < (lhs: Score, rhs: Score) -> Bool {
    lhs.value < rhs.value
  }
}

/// How close the choice of a Suggestion was: the score of its first-ranked
/// Photo less that of the second, from -1 to 1. Below 0 where a favorite or
/// an edited Photo ranks ahead of one that scores higher; 0 for a Suggestion
/// of fewer than two Photos.
public struct Confidence: Sendable, Hashable, Comparable, ExpressibleByFloatLiteral,
  ExpressibleByIntegerLiteral
{
  /// From -1 to 1.
  public let value: Double

  public init(_ value: Double) {
    self.value = value
  }

  /// The confidence of a first-ranked Photo of the score given over a
  /// second of the other score given.
  public init(of first: Score, over second: Score) {
    self.init(first.value - second.value)
  }

  public init(floatLiteral value: Double) {
    self.init(value)
  }

  public init(integerLiteral value: Int) {
    self.init(Double(value))
  }

  public static func < (lhs: Confidence, rhs: Confidence) -> Bool {
    lhs.value < rhs.value
  }
}
