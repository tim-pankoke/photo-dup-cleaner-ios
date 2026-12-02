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
