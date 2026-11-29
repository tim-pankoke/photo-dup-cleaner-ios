#if DEBUG
  import CoreGraphics

  /// An image drawn in code, never taken from a real photo (CLAUDE.md, Data
  /// and secrets): a gradient with shapes on it, whose colors and places a
  /// seed decides, or a single gray level all over. It is drawn in proportion
  /// to the size it is rendered at, so that a thumbnail shows what a larger
  /// rendering shows.
  public struct GeneratedImage: Sendable, Hashable {
    private enum Kind: Sendable, Hashable {
      case shapes(seed: UInt64)
      case flat(gray: CGFloat)
    }

    private let kind: Kind

    /// Shapes on a gradient, whose colors and places the seed decides.
    public init(seed: UInt64) {
      kind = .shapes(seed: seed)
    }

    private init(_ kind: Kind) {
      self.kind = kind
    }

    /// One gray level all over, from 0 for black to 1 for white, which the
    /// Stand-in analyzer cannot analyze (`StandInAnalyzer.Error.noContrast`),
    /// so that a Fixture holds a Photo that fails.
    public static func flat(gray: CGFloat) -> GeneratedImage {
      GeneratedImage(.flat(gray: gray))
    }

    public func render(_ size: PixelSize) -> CGImage {
      switch kind {
      case .shapes(let seed): shapes(seed: seed, size: size)
      case .flat(let gray):
        Bitmap.image(width: size.width, height: size.height) { context in
          context.setFillColor(CGColor(gray: gray, alpha: 1))
          context.fill(CGRect(x: 0, y: 0, width: size.width, height: size.height))
        }
      }
    }

    private func shapes(seed: UInt64, size: PixelSize) -> CGImage {
      var random = SeededRandomNumbers(seed: seed)
      let width = CGFloat(size.width)
      let height = CGFloat(size.height)
      func point() -> CGPoint {
        CGPoint(x: random.unit() * width, y: random.unit() * height)
      }

      return Bitmap.image(width: size.width, height: size.height) { context in
        let background = CGGradient(
          colorsSpace: CGColorSpaceCreateDeviceRGB(),
          colors: [random.color(), random.color()] as CFArray, locations: [0, 1])
        if let background {
          context.drawLinearGradient(
            background, start: point(), end: point(),
            options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
        }
        for _ in 0..<8 {
          context.setFillColor(random.color())
          let shape = CGRect(
            origin: point(),
            size: CGSize(
              width: (0.1 + 0.4 * random.unit()) * width,
              height: (0.1 + 0.4 * random.unit()) * height)
          )
          .offsetBy(dx: -0.25 * width, dy: -0.25 * height)
          if random.unit() < 0.5 {
            context.fillEllipse(in: shape)
          } else {
            context.fill(shape)
          }
        }
      }
    }
  }

  /// SplitMix64: the same seed gives the same numbers on every machine.
  private struct SeededRandomNumbers {
    private var state: UInt64

    init(seed: UInt64) {
      state = seed
    }

    mutating func next() -> UInt64 {
      state &+= 0x9E37_79B9_7F4A_7C15
      var z = state
      z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
      z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
      return z ^ (z >> 31)
    }

    /// A number from 0 up to 1.
    mutating func unit() -> CGFloat {
      CGFloat(next() >> 11) / CGFloat(1 << 53)
    }

    mutating func color() -> CGColor {
      CGColor(red: unit(), green: unit(), blue: unit(), alpha: 1)
    }
  }
#endif
