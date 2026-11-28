/// The default thresholds of spec 0001 (Settings), on the squared scale of
/// ADR 0003, which the Stand-in analyzer and the Fixtures are built to hold.
/// Once the Settings arrive, the tests take them from there.
enum DefaultThreshold {
  /// The Duplicate threshold.
  static let duplicate: Float = 0.10
  /// The Similar threshold.
  static let similar: Float = 0.50
}
