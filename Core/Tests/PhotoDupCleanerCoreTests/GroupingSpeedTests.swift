// The synthetic feature prints come from the Stand-ins' seeded numbers, which
// debug builds alone hold.
#if DEBUG
  import Accelerate
  import PhotoDupCleanerCore
  import Testing

  /// A library the size of the User's, 8,000 Photos a minute apart (spec
  /// 0001), with an Analysis each whose feature print is a unit vector of 768
  /// numbers, as Vision's are, which holds every kind of pair the app keeps:
  ///
  /// - **Copies**: the last 1,000 Photos copy the first 1,000, each 0.0025 to
  ///   0.06 from the Photo it copies, and far from it in creation order.
  /// - **Series**: the 3,000 Photos after the first 1,000 come in 500 series
  ///   of six shots of one scene each, next to each other in creation order,
  ///   each about 0.2 to 0.4 from the others of its series: under the
  ///   highest Duplicate threshold, so that the app keeps their 7,500 pairs
  ///   among those of every Photo, and over the default one. Each forms a
  ///   Similar Cluster, joined by the shots within two minutes of each other.
  /// - **Loose series**: the next 3,000 Photos come in 500 series of six
  ///   shots of one scene each, about 0.65 to 0.9 from the others of its series:
  ///   over the highest Duplicate threshold, so that the app keeps their 7,500
  ///   pairs among those of the next Photos taken within ten minutes, and
  ///   over the default Similar threshold, so that they form no Cluster.
  ///
  /// Any other two lie about 2 apart, as two unit vectors of random
  /// directions do.
  private func libraryWithCopiesAndSeries() -> (photos: [Photo], analyses: [Analysis]) {
    var random = SeededRandomNumbers(seed: 2)
    // A step of s across a unit vector moves it 2 − 2/√(1 + s²) away, about
    // s² for a small s; two steps of s and t from one vector lie about
    // 2 − 2/√((1 + s²)(1 + t²)) apart.
    func stepped(_ print: [Float], toward noise: [Float], by steps: Range<Float>) -> [Float] {
      let step = Float.random(in: steps, using: &random)
      return unitVector(vDSP.add(multiplication: (unitVector(noise), step), print))
    }
    let distinct = randomFeaturePrints(2_000, numbers: 768, in: -1..<1).map(unitVector)
    let (copied, scenes, looseScenes) = (
      distinct[..<1_000], distinct[1_000..<1_500], distinct[1_500...]
    )
    let series = zip(
      scenes.flatMap { Array(repeating: $0, count: 6) },
      randomFeaturePrints(3_000, numbers: 768, in: -1..<1, seed: 4)
    ).map { stepped($0, toward: $1, by: 0.35..<0.48) }
    let looseSeries = zip(
      looseScenes.flatMap { Array(repeating: $0, count: 6) },
      randomFeaturePrints(3_000, numbers: 768, in: -1..<1, seed: 5)
    ).map { stepped($0, toward: $1, by: 0.75..<0.9) }
    let copies = zip(copied, randomFeaturePrints(1_000, numbers: 768, in: -1..<1, seed: 3))
      .map { stepped($0, toward: $1, by: 0.05..<0.25) }
    let photos = (0..<8_000).map { photo("photo-\($0 + 1)", takenDaysLater: Double($0) / 1_440) }
    let analyses = zip(photos, Array(copied) + series + looseSeries + copies).map {
      analysis(of: $0.id, featurePrint: $1)
    }
    return (photos, analyses)
  }

  private func unitVector(_ numbers: [Float]) -> [Float] {
    vDSP.divide(numbers, sqrt(vDSP.sumOfSquares(numbers)))
  }

  /// The Clusters and the Near Misses of the Photos, grouped from the
  /// Distances given with the settings given, as the Library Model groups
  /// them after a Scan, at launch, and again after a changed setting.
  private func grouped(
    _ photos: [Photo], from analyses: [Analysis], distances: KeptDistances, settings: Settings
  ) -> (clusters: [Cluster], nearMisses: [PairWithTimeGap]) {
    let findings = Dictionary(uniqueKeysWithValues: analyses.map { ($0.photoID, $0.findings) })
    return (
      Grouping.clusters(of: photos, findings: findings, distances: distances, settings: settings),
      Grouping.nearMisses(
        of: photos, findings: findings, distances: distances, settings: settings.grouping)
    )
  }

  /// It times what the app runs after a Scan, and the measured times are in
  /// `docs/research/grouping-speed.md`.
  @Test func computingTheDistancesOfEightThousandAnalysesAndGroupingThemTakesUnderTenSeconds()
    async
  {
    let (photos, analyses) = libraryWithCopiesAndSeries()
    var distances = KeptDistances()
    var clusters: [Cluster] = []

    let elapsed = await ContinuousClock().measure {
      distances = await Grouping.keptDistances(of: photos, from: analyses)
      clusters =
        grouped(photos, from: analyses, distances: distances, settings: Settings()).clusters
    }

    #expect(elapsed < .seconds(10))
    // The pairs of the copies and of both kinds of series, and no other.
    let pairsOfSeries = 500 * 15
    #expect(distances.pairs.count == 1_000 + 2 * pairsOfSeries)
    let tiers = Dictionary(grouping: clusters, by: \.tier)
    #expect(tiers[.duplicate]?.count == 1_000)
    #expect(tiers[.duplicate, default: []].allSatisfy { $0.photos.count == 2 })
    #expect(tiers[.similar]?.count == 500)
    #expect(tiers[.similar, default: []].allSatisfy { $0.photos.count == 6 })
  }

  /// It times what the app runs when the User moves a slider, from the
  /// Distances it kept after a Scan, and the measured times are in
  /// `docs/research/grouping-speed.md`. The Similar threshold moved to 0.6
  /// leaves the Clusters as they were, and makes the closest pairs of the
  /// loose series, from about 0.7 apart, Near Misses: more than the 200
  /// listed.
  @Test func groupingEightThousandAnalysesAgainAfterAChangedSettingTakesUnderASecond() async {
    let (photos, analyses) = libraryWithCopiesAndSeries()
    let distances = await Grouping.keptDistances(of: photos, from: analyses)
    var settings = Settings()
    settings.grouping.similarThreshold = 0.6
    var found: (clusters: [Cluster], nearMisses: [PairWithTimeGap]) = ([], [])

    let elapsed = ContinuousClock().measure {
      found = grouped(photos, from: analyses, distances: distances, settings: settings)
    }

    #expect(elapsed < .seconds(1))
    let tiers = Dictionary(grouping: found.clusters, by: \.tier)
    #expect(tiers[.duplicate]?.count == 1_000)
    #expect(tiers[.similar]?.count == 500)
    #expect(found.nearMisses.count == GroupingSettings.nearMissLimit)
    #expect(found.nearMisses.allSatisfy { 0.6 <= $0.distance && $0.distance <= 0.8 })
  }
#endif
