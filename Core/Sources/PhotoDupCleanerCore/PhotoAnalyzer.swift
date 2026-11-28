import CoreGraphics

/// Finds in a Photo's thumbnail what its Analysis keeps. For the app, the
/// Vision analyzer of spec 0001 is to implement it; tests and UI tests
/// analyze with the Stand-in analyzer, since Vision gives no usable results
/// in the simulator (ADR 0003).
public protocol PhotoAnalyzer: Sendable {
  func analyze(_ thumbnail: CGImage) async throws -> Analysis.Findings
}
