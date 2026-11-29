// The synthetic feature prints come from the Stand-ins' seeded numbers, which
// debug builds alone hold.
#if DEBUG
  import Accelerate
  import PhotoDupCleanerCore
  import Testing

  /// A library the size of the User's, 8,000 Photos a minute apart (spec
  /// 0001), with an Analysis each whose feature print is a unit vector of 768
  /// numbers, as Vision's are. The last 1,000 are copies of the first 1,000,
  /// each 0.0025 to 0.06 from the Photo it copies; any other two lie about 2 apart,
  /// as two unit vectors of random directions do.
  private func libraryWithAThousandCopies() -> (photos: [Photo], analyses: [Analysis]) {
    let distinct = randomFeaturePrints(7_000, numbers: 768, in: -1..<1).map(unitVector)
    var random = SeededRandomNumbers(seed: 2)
    let copies = zip(distinct, randomFeaturePrints(1_000, numbers: 768, in: -1..<1, seed: 3))
      .map { copied, noise in
        // A step of s across a unit vector moves it about s² away.
        let step = Float.random(in: 0.05..<0.25, using: &random)
        return unitVector(vDSP.add(multiplication: (unitVector(noise), step), copied))
      }
    let photos = (0..<8_000).map { photo("photo-\($0 + 1)", takenDaysLater: Double($0) / 1_440) }
    let analyses = zip(photos, distinct + copies).map { analysis(of: $0.id, featurePrint: $1) }
    return (photos, analyses)
  }

  private func unitVector(_ numbers: [Float]) -> [Float] {
    vDSP.divide(numbers, sqrt(vDSP.sumOfSquares(numbers)))
  }

  /// The measured times are in `docs/research/grouping-speed.md`.
  @Test func computingTheDistancesOfEightThousandAnalysesAndGroupingThemTakesUnderTenSeconds() {
    let (photos, analyses) = libraryWithAThousandCopies()
    var clusters: [Cluster] = []

    let elapsed = ContinuousClock().measure {
      let distances = PhotoPair.pairs(
        of: analyses, atMost: GroupingSettings.duplicateThresholds.upperBound)
      clusters = Grouping.clusters(of: photos, distances: distances, settings: GroupingSettings())
    }

    #expect(elapsed < .seconds(10))
    #expect(clusters.count == 1_000)
    #expect(clusters.allSatisfy { $0.photos.count == 2 && $0.tier == .duplicate })
  }
#endif
