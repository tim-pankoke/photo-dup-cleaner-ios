#if DEBUG
  import CoreGraphics

  /// An image drawn in code, never taken from a real photo (CLAUDE.md, Data
  /// and secrets): a gradient with shapes on it, whose colors and places a
  /// seed decides, with a ball rolling across them from one shot of a series
  /// to the next; one such image fading into another; or a single gray level
  /// all over. It is drawn in proportion to the size it is rendered at, so
  /// that a thumbnail shows what a larger rendering shows.
  public struct GeneratedImage: Sendable, Hashable {
    private enum Kind: Sendable, Hashable {
      /// Where `shot` is nil, without the ball.
      case shapes(seed: UInt64, shot: Int?)
      case flat(gray: CGFloat)
      /// The first image, with the second drawn over it at the opacity
      /// given.
      indirect case fading(GeneratedImage, into: GeneratedImage, by: CGFloat)
    }

    private let kind: Kind

    /// Shapes on a gradient, whose colors and places the seed decides.
    public init(seed: UInt64) {
      kind = .shapes(seed: seed, shot: nil)
    }

    /// The shots of a series can number from 1 to 5.
    private static let shots = 1...5

    /// The same shapes, as shot `number` of a series of them, from 1 to 5: a
    /// ball, white with a black middle, lies in front of them, rolled a fifth
    /// of the way further across with each shot. So under the Stand-in
    /// analyzer any two shots of one series lie about as far apart, farther
    /// than the copy threshold of 0.10 and closer than the default similarity
    /// threshold of 0.18, where the shapes behind the ball give it enough
    /// contrast, and not too much (`Fixture.series`). Only an image of shapes
    /// has shots.
    public func shot(_ number: Int) -> GeneratedImage {
      precondition(Self.shots.contains(number), "No shot \(number) of a series")
      guard case .shapes(let seed, _) = kind else {
        preconditionFailure("No shots of an image of one gray level")
      }
      return GeneratedImage(.shapes(seed: seed, shot: number))
    }

    private init(_ kind: Kind) {
      self.kind = kind
    }

    /// The image, with the other one drawn over it at the opacity given, from
    /// 0, which leaves the image as it is, to 1, which shows the other alone:
    /// as the shots of a series show the view turning from one scene to
    /// another. Under the Stand-in analyzer, its Distance to the image grows
    /// with the opacity, smoothly, so that the shots of such a series each lie
    /// close to the one before, and far from the first
    /// (`Fixture.seriesWithAChain`).
    public func fading(into other: GeneratedImage, by opacity: CGFloat) -> GeneratedImage {
      GeneratedImage(.fading(self, into: other, by: opacity))
    }

    /// One gray level all over, from 0 for black to 1 for white, which the
    /// Stand-in analyzer cannot analyze (`StandInAnalyzer.Error.noContrast`),
    /// so that a Fixture holds a Photo that fails.
    public static func flat(gray: CGFloat) -> GeneratedImage {
      GeneratedImage(.flat(gray: gray))
    }

    public func render(_ size: PixelSize) -> CGImage {
      let whole = CGRect(x: 0, y: 0, width: size.width, height: size.height)
      switch kind {
      case .shapes(let seed, let shot):
        return shapes(seed: seed, shot: shot, size: size)
      case .flat(let gray):
        return Bitmap.image(width: size.width, height: size.height) { context in
          context.setFillColor(CGColor(gray: gray, alpha: 1))
          context.fill(whole)
        }
      case .fading(let image, let other, let opacity):
        let (below, above) = (image.render(size), other.render(size))
        return Bitmap.image(width: size.width, height: size.height) { context in
          context.draw(below, in: whole)
          context.setAlpha(opacity)
          context.draw(above, in: whole)
        }
      }
    }

    private func shapes(seed: UInt64, shot: Int?, size: PixelSize) -> CGImage {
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
        if let shot {
          // 0.17 of the height across, a fifth of the width further on with
          // each shot, so that the balls of two shots never overlap.
          let side = 0.17 * height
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
