#if DEBUG
  import Accelerate
  import CoreGraphics

  /// The Stand-in for Vision (ADR 0003). It derives everything from the
  /// thumbnail's pixels in shades of gray, most of it from a small version of
  /// 32 × 32, so that copies of a generated image lie close together, as real
  /// copies do under Vision:
  ///
  /// - **The feature print** is that grayscale version less its mean gray,
  ///   normalized to a unit vector (spec 0001, The Stand-ins). Its Distances
  ///   are squared Euclidean, as Vision's are, and lie from 0 to 4. Different
  ///   generated images lie farther apart than the loosest similarity
  ///   threshold of 0.30, a resized copy within the copy threshold of 0.10 of
  ///   its image. Without the mean taken off, every number would be positive,
  ///   and different images would lie closer together than some shots of one
  ///   series.
  /// - **The aesthetics score** grows with the contrast: from -1 for an image
  ///   of one gray level to 1 for one half black and half white.
  /// - **A utility image** is one of which more than half is a single gray
  ///   level, as a screenshot's flat background is.
  /// - **The sharpness** is the variance of the Laplacian of the whole
  ///   thumbnail, as the Vision analyzer finds it too
  ///   (`Analysis.Findings.sharpness(of:)`).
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
      let grays = shadesOfGray(levels)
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
        sharpness: Analysis.Findings.sharpness(of: thumbnail))
    }

    /// The image drawn at 32 × 32 in 8-bit shades of gray, row by row.
    private static func grayLevels(of image: CGImage) -> [UInt8] {
      Bitmap.bytes(
        of: image, width: side, height: side, colorSpace: CGColorSpaceCreateDeviceGray())
    }

    private static func mostCommonLevelCount(_ levels: [UInt8]) -> Int {
      var counts = [Int](repeating: 0, count: 256)
      for level in levels {
        counts[Int(level)] += 1
      }
      return counts.max() ?? 0
    }
  }
#endif
