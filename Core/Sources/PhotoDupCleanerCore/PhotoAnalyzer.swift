import CoreGraphics

/// Finds in a Photo's thumbnail what its Analysis keeps. The app analyzes
/// with Vision; tests and UI tests with the stand-in analyzer, since Vision
/// gives no usable results in the simulator (ADR 0003).
public protocol PhotoAnalyzer: Sendable {
  func analyze(_ thumbnail: CGImage) async throws -> Analysis.Findings
}
