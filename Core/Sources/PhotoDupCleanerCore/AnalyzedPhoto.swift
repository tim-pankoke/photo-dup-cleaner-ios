/// A Photo, as the library handed it out, with the findings of its
/// Analysis: what a Photo Group is made of, which gives it the Distances of
/// its pairs, from their feature prints, and its Suggestion (`Ranking`). Its
/// favorite and edited status come from the library, the findings from the
/// Analysis, so that a favorite set after the Analysis counts.
public struct AnalyzedPhoto: Sendable, Hashable {
  public let photo: Photo
  public let findings: Analysis.Findings

  public init(_ photo: Photo, findings: Analysis.Findings) {
    self.photo = photo
    self.findings = findings
  }
}
