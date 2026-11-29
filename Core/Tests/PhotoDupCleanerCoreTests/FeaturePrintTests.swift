import PhotoDupCleanerCore
import Testing

@Test func theDistanceOfTwoFeaturePrintsIsTheSquareOfTheirEuclideanDistance() {
  let a = FeaturePrint([1, 0, 0])
  let b = FeaturePrint([0, 0.6, 0.8])

  // (1 - 0)² + (0 - 0.6)² + (0 - 0.8)² = 1 + 0.36 + 0.64
  #expect(abs(a.distance(to: b).value - 2) < 1e-6)
}

@Test func aFeaturePrintIsAtDistanceZeroFromItself() {
  let print = FeaturePrint([0.6, 0.8])

  #expect(print.distance(to: print) == 0)
}
