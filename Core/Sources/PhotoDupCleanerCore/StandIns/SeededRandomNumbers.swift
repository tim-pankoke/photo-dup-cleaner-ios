#if DEBUG
  /// SplitMix64: numbers that look random, and that the seed decides, so that
  /// the same seed gives the same numbers on every machine. The Stand-ins'
  /// generated images draw their colors and places with it, and tests their
  /// synthetic feature prints.
  public struct SeededRandomNumbers: RandomNumberGenerator {
    private var state: UInt64

    public init(seed: UInt64) {
      state = seed
    }

    public mutating func next() -> UInt64 {
      state &+= 0x9E37_79B9_7F4A_7C15
      var z = state
      z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
      z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
      return z ^ (z >> 31)
    }
  }
#endif
