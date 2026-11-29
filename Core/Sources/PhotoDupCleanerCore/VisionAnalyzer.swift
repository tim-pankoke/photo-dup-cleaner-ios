import CoreGraphics
import Foundation
import Vision

/// The analyzer of the app: it finds in a Photo's thumbnail what its Analysis
/// keeps, with Vision's Swift API of iOS 18 and later (ADR 0003). It runs
/// three requests at once, and computes the sharpness itself:
///
/// - **The feature print**, from `GenerateImageFeaturePrintRequest`: Vision's
///   768 numbers, as `Float`s. Their squared Euclidean distance
///   (`FeaturePrint.distance(to:)`) is Vision's own `distance(to:)`.
/// - **The aesthetics score** and **whether the Photo is a utility image**,
///   from `CalculateImageAestheticsScoresRequest`, as Vision gives them.
/// - **The face capture quality**, from `DetectFaceCaptureQualityRequest`:
///   the lowest quality of the Photo's faces, or nil where Vision finds none.
/// - **The sharpness**, computed from the pixels with Accelerate
///   (`Analysis.Findings.sharpness(of:)`).
///
/// Vision gives no usable results in the simulator, so this analyzer is
/// proven under `swift test` on the Mac only, and the simulator analyzes with
/// the Stand-in (ADR 0003).
public struct VisionAnalyzer: PhotoAnalyzer {
  public enum Error: Swift.Error, Equatable {
    /// Vision's feature print does not hold its numbers as `Float`s.
    case featurePrintNotOfFloats
  }

  public init() {}

  // The requests' revisions are pinned, so that a new SDK cannot change them
  // unseen: another revision makes every stored Analysis and every threshold
  // invalid (ADR 0003), and moving to it raises `Analysis.currentVersion`.

  public func analyze(_ thumbnail: CGImage) async throws -> Analysis.Findings {
    async let featurePrint = GenerateImageFeaturePrintRequest(.revision2).perform(on: thumbnail)
    async let aesthetics = CalculateImageAestheticsScoresRequest(.revision1)
      .perform(on: thumbnail)
    async let faces = DetectFaceCaptureQualityRequest(.revision3).perform(on: thumbnail)
    let scores = try await aesthetics
    return Analysis.Findings(
      featurePrint: try Self.featurePrint(await featurePrint),
      aestheticsScore: scores.overallScore, isUtility: scores.isUtility,
      faceCaptureQuality: try await faces.compactMap { $0.captureQuality?.score }.min(),
      sharpness: Analysis.Findings.sharpness(of: thumbnail))
  }

  /// The observation's numbers, which its `data` holds as `Float`s. They are
  /// copied out byte by byte, since `data` promises no alignment.
  private static func featurePrint(_ observation: FeaturePrintObservation) throws -> FeaturePrint {
    guard observation.elementType == .float,
      observation.data.count == observation.elementCount * MemoryLayout<Float>.size
    else { throw Error.featurePrintNotOfFloats }
    var numbers = [Float](repeating: 0, count: observation.elementCount)
    _ = numbers.withUnsafeMutableBytes { observation.data.copyBytes(to: $0) }
    return FeaturePrint(numbers)
  }
}
