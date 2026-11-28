#if DEBUG
  import Accelerate
  import CoreGraphics

  /// The Stand-in for Vision (ADR 0003). It derives everything from the
  /// thumbnail's pixels in shades of gray, most of it from a small version of
  /// 32 × 32, so that copies of a generated image lie close together, as real
  /// copies do under Vision:
  ///
  /// - **The feature print** is that grayscale version less its mean gray,
  ///   normalized to a unit vector (spec 0001, The Stand-ins). Its distances
  ///   are squared Euclidean, as Vision's are, and lie from 0 to 4. Different
  ///   generated images lie farther apart than the default Similar threshold
  ///   of 0.5, a resized copy within the default Duplicate threshold of 0.10
  ///   of its image. Without the mean taken off, every number would be
  ///   positive, and different images would lie closer than 0.5.
  /// - **The aesthetics score** grows with the contrast: from -1 for an image
  ///   of one gray level to 1 for one half black and half white.
  /// - **A utility image** is one of which more than half is a single gray
  ///   level, as a screenshot's flat background is.
  /// - **The sharpness** is the variance of the Laplacian of the whole
  ///   thumbnail, as `Analysis.Findings.sharpness` has it.
  /// - **No face**: Vision finds none in a generated image either
  ///   (`docs/research/vision-photokit-swiftdata-in-tests.md`).
  public struct StandInAnalyzer: PhotoAnalyzer {
    public enum Error: Swift.Error, Equatable {
      /// The image is of one gray level, so its feature print has no
      /// direction to normalize.
      case noContrast
    }

    private static let side = 32

    public init() {}

    public func analyze(_ thumbnail: CGImage) async throws -> Analysis.Findings {
      let levels = Self.grayLevels(of: thumbnail)
      let grays = Self.grays(levels)
      let centered = vDSP.add(-vDSP.mean(grays), grays)
      let length = sqrt(vDSP.sumOfSquares(centered))
      // Any two gray levels apart lie at least 1/255 · √(1023/1024) ≈ 0.004
      // from their mean; one gray level lies at 0.
      guard length > 0.001 else { throw Error.noContrast }
      let standardDeviation = length / sqrt(Float(grays.count))
      return Analysis.Findings(
        featurePrint: FeaturePrint(vDSP.divide(centered, length)),
        aestheticsScore: min(1, 4 * standardDeviation - 1),
        isUtility: Self.mostCommonLevelCount(levels) * 2 > levels.count,
        faceCaptureQuality: nil,
        sharpness: Self.varianceOfTheLaplacian(of: thumbnail))
    }

    /// The image drawn at the size given in 8-bit shades of gray, row by row.
    private static func grayLevels(of image: CGImage, width: Int = side, height: Int = side)
      -> [UInt8]
    {
      var levels = [UInt8](repeating: 0, count: width * height)
      levels.withUnsafeMutableBytes { buffer in
        let context = CGContext(
          data: buffer.baseAddress, width: width, height: height, bitsPerComponent: 8,
          bytesPerRow: width,
          space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGImageAlphaInfo.none.rawValue)
        context?.interpolationQuality = .high
        context?.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
      }
      return levels
    }

    private static func grays(_ levels: [UInt8]) -> [Float] {
      vDSP.divide(vDSP.integerToFloatingPoint(levels, floatingPointType: Float.self), 255)
    }

    private static func mostCommonLevelCount(_ levels: [UInt8]) -> Int {
      var counts = [Int](repeating: 0, count: 256)
      for level in levels {
        counts[Int(level)] += 1
      }
      return counts.max() ?? 0
    }

    /// The variance of the 4-neighbour Laplacian of the image in shades of
    /// gray, at its own size, over its inner pixels: the convolution leaves
    /// the outer ones at 0.
    private static func varianceOfTheLaplacian(of image: CGImage) -> Float {
      let width = image.width
      let height = image.height
      guard width > 2, height > 2 else { return 0 }
      let laplacian = vDSP.convolve(
        grays(grayLevels(of: image, width: width, height: height)), rowCount: height,
        columnCount: width,
        with3x3Kernel: [0, 1, 0, 1, -4, 1, 0, 1, 0])
      var inner: [Float] = []
      inner.reserveCapacity((width - 2) * (height - 2))
      for row in 1..<(height - 1) {
        inner.append(contentsOf: laplacian[(row * width + 1)..<(row * width + width - 1)])
      }
      return vDSP.meanSquare(vDSP.add(-vDSP.mean(inner), inner))
    }
  }
#endif
