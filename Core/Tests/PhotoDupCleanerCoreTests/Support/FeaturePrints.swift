#if DEBUG
  import PhotoDupCleanerCore

  /// `count` lists of `numbers` numbers each, as feature prints hold, each
  /// number drawn from `range`, the same for the same seed.
  func randomFeaturePrints(
    _ count: Int, numbers: Int, in range: Range<Float>, seed: UInt64 = 1
  ) -> [[Float]] {
    var random = SeededRandomNumbers(seed: seed)
    return (0..<count).map { _ in
      (0..<numbers).map { _ in Float.random(in: range, using: &random) }
    }
  }
#endif
