#if DEBUG
  import CoreGraphics

  /// An image drawn in code, never taken from a real photo (CLAUDE.md, Data
  /// and secrets): a gradient with shapes on it, whose colors and places a
  /// seed decides, with a ball rolling across them from one shot of a series
  /// to the next, and all of it shifted across once the camera moved; or a
  /// single gray level all over. It is drawn in proportion to the size it is
  /// rendered at, so that a thumbnail shows what a larger rendering shows.
  public struct GeneratedImage: Sendable, Hashable {
    private enum Kind: Sendable, Hashable {
      /// Where `shot` is nil, without the ball. Everything in it lies `pan`
      /// of its width further across.
      case shapes(seed: UInt64, shot: Int?, pan: CGFloat)
      case flat(gray: CGFloat)
    }

    private let kind: Kind

    /// Shapes on a gradient, whose colors and places the seed decides.
    public init(seed: UInt64) {
      kind = .shapes(seed: seed, shot: nil, pan: 0)
    }

    /// The shots of a series can number from 1 to 5.
    private static let shots = 1...5

    /// The same shapes, as shot `number` of a series of them, from 1 to 5: a
    /// ball, white with a black middle, lies in front of them, rolled a fifth
    /// of the way further across with each shot. So under the Stand-in
    /// analyzer any two shots of one series lie about as far apart, farther
    /// than the default Duplicate threshold of 0.10 and closer than the
    /// default Similar threshold of 0.5, where the shapes behind the ball give
    /// it enough contrast (`Fixture.series`). An image of one gray level has
    /// no shots.
    public func shot(_ number: Int) -> GeneratedImage {
      precondition(Self.shots.contains(number), "No shot \(number) of a series")
      guard case .shapes(let seed, _, let pan) = kind else {
        preconditionFailure("No shots of an image of one gray level")
      }
      return GeneratedImage(.shapes(seed: seed, shot: number, pan: pan))
    }

    /// The same image, as shot once the camera moved: everything in it, the
    /// gradient, the shapes and the ball, lies the share of its width given
    /// further across. Under the Stand-in analyzer, a shot of a series moved
    /// by 0.055 lies from 0.55 to 0.65 from the other shots, just too far
    /// apart for the default Similar threshold of 0.5 (`Fixture.nearMisses`).
    /// An image of one gray level does not move.
    public func panned(by share: CGFloat) -> GeneratedImage {
      guard case .shapes(let seed, let shot, _) = kind else {
        preconditionFailure("An image of one gray level does not move")
      }
      return GeneratedImage(.shapes(seed: seed, shot: shot, pan: share))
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
      case .shapes(let seed, let shot, let pan):
        shapes(seed: seed, shot: shot, pan: pan, size: size)
      case .flat(let gray):
        Bitmap.image(width: size.width, height: size.height) { context in
          context.setFillColor(CGColor(gray: gray, alpha: 1))
          context.fill(CGRect(x: 0, y: 0, width: size.width, height: size.height))
        }
      }
    }

    private func shapes(seed: UInt64, shot: Int?, pan: CGFloat, size: PixelSize) -> CGImage {
      var random = SeededRandomNumbers(seed: seed)
      let width = CGFloat(size.width)
      let height = CGFloat(size.height)
      func point() -> CGPoint {
        CGPoint(x: random.unit() * width, y: random.unit() * height)
      }

      return Bitmap.image(width: size.width, height: size.height) { context in
        context.translateBy(x: pan * width, y: 0)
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
        if let shot {
          // A fifth of the height across, a fifth of the width further on
          // with each shot, so that the balls of two shots never overlap.
          let side = 0.2 * height
          let ball = CGRect(
            x: (0.05 + 0.2 * CGFloat(shot - 1)) * width, y: 0.4 * height, width: side,
            height: side)
          context.setFillColor(CGColor(gray: 1, alpha: 1))
          context.fillEllipse(in: ball)
          context.setFillColor(CGColor(gray: 0, alpha: 1))
          context.fillEllipse(in: ball.insetBy(dx: side / 4, dy: side / 4))
        }
      }
    }
  }

  extension SeededRandomNumbers {
    /// A number from 0 up to 1.
    fileprivate mutating func unit() -> CGFloat {
      CGFloat(next() >> 11) / CGFloat(1 << 53)
    }

    fileprivate mutating func color() -> CGColor {
      CGColor(red: unit(), green: unit(), blue: unit(), alpha: 1)
    }
  }
#endif
