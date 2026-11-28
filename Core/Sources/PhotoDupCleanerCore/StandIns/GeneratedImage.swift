#if DEBUG
  import CoreGraphics

  /// An image drawn in code from a seed, never taken from a real photo
  /// (CLAUDE.md, Data and secrets): a gradient with shapes on it, whose colors
  /// and places the seed decides. It is drawn in proportion to the size it is
  /// rendered at, so that a thumbnail shows what a larger rendering shows.
  public struct GeneratedImage: Sendable, Hashable {
    public let seed: UInt64

    public init(seed: UInt64) {
      self.seed = seed
    }

    public func render(_ size: PixelSize) -> CGImage {
      guard
        let context = CGContext(
          data: nil, width: size.width, height: size.height, bitsPerComponent: 8, bytesPerRow: 0,
          space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)
      else { preconditionFailure("No bitmap context of \(size.width) × \(size.height)") }
      var random = SeededRandomNumbers(seed: seed)
      let width = CGFloat(size.width)
      let height = CGFloat(size.height)
      func point() -> CGPoint {
        CGPoint(x: random.unit() * width, y: random.unit() * height)
      }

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
            width: (0.1 + 0.4 * random.unit()) * width, height: (0.1 + 0.4 * random.unit()) * height
          )
        )
        .offsetBy(dx: -0.25 * width, dy: -0.25 * height)
        if random.unit() < 0.5 {
          context.fillEllipse(in: shape)
        } else {
          context.fill(shape)
        }
      }
      guard let image = context.makeImage() else {
        preconditionFailure("No image from a bitmap context")
      }
      return image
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
