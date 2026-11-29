import CoreGraphics

/// Finds in a Photo's thumbnail what its Analysis keeps. For the app,
/// `VisionAnalyzer` implements it with Vision; tests and UI tests analyze with
/// the Stand-in analyzer, since Vision gives no usable results in the
/// simulator (ADR 0003).
public protocol PhotoAnalyzer: Sendable {
  func analyze(_ thumbnail: CGImage) async throws -> Analysis.Findings
}
