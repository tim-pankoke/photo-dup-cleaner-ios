// The Stand-ins exist in debug builds only, and so do their tests.
#if DEBUG
  import CoreGraphics
  import PhotoDupCleanerCore
  import Testing

  private let analyzer = StandInAnalyzer()
  private let thumbnailSize = PixelSize(width: 512, height: 384)

  private func findings(_ image: CGImage) async throws -> Analysis.Findings {
    try await analyzer.analyze(image)
  }

  private func findings(seed: UInt64) async throws -> Analysis.Findings {
    try await findings(GeneratedImage(seed: seed).render(thumbnailSize))
  }

  /// Summed in `Double`, since a `Float` sum of a thousand small squares
  /// drifts by more than the tolerance.
  private func squaredLength(_ print: FeaturePrint) -> Double {
    print.numbers.reduce(0) { $0 + Double($1) * Double($1) }
  }

  @Test func theStandInsFeaturePrintIsAUnitVector() async throws {
    #expect(abs(squaredLength(try await findings(seed: 1).featurePrint) - 1) < 1e-5)
  }

  @Test func anImageAndItsExactCopyAreAtDistanceZero() async throws {
    let print = try await findings(seed: 1).featurePrint
    let copy = try await findings(seed: 1).featurePrint

    #expect(print.distance(to: copy) == 0)
  }

  @Test func anImageAndItsResizedCopyAreCloserThanTheCopyThreshold() async throws {
    let image = GeneratedImage(seed: 1).render(thumbnailSize)
    let print = try await findings(image).featurePrint
    let copy = try await findings(resized(image, width: 256, height: 192)).featurePrint

    #expect(print.distance(to: copy) < DefaultThreshold.copy)
  }

  @Test(arguments: [(1, 2), (3, 4), (5, 6)] as [(UInt64, UInt64)])
  func twoDifferentImagesAreFartherApartThanTheLoosestSimilarityThreshold(
    seed: UInt64, other: UInt64
  ) async throws {
    let print = try await findings(seed: seed).featurePrint
    let different = try await findings(seed: other).featurePrint

    #expect(print.distance(to: different) > GroupingSettings.similarityThresholds.upperBound)
  }

  @Test func anImageFadingIntoAnotherLiesTheFartherFromItTheMoreOpaqueTheOther() async throws {
    let (image, other) = (GeneratedImage(seed: 64), GeneratedImage(seed: 65))
    let print = try await findings(image.render(thumbnailSize)).featurePrint
    var distances: [Distance] = []

    for opacity in [0, 0.25, 0.5, 0.75, 1] as [CGFloat] {
      let faded = try await findings(image.fading(into: other, by: opacity).render(thumbnailSize))
      distances.append(print.distance(to: faded.featurePrint))
    }

    #expect(distances.first == 0)
    #expect(distances == distances.sorted())
    #expect(Set(distances).count == distances.count)
    let fadedAllTheWay = try await findings(other.render(thumbnailSize)).featurePrint
    #expect(try #require(distances.last) == print.distance(to: fadedAllTheWay))
  }

  @Test func theStandInSeesOnlyShadesOfGray() async throws {
    let image = GeneratedImage(seed: 1).render(thumbnailSize)
    let print = try await findings(image).featurePrint
    let gray = try await findings(grayscale(image)).featurePrint

    #expect(print.distance(to: gray) < 0.001)
  }

  @Test func anImageOfOneGrayLevelCannotBeAnalyzed() async {
    let flat = grayImage(width: 32, height: 32, levels: Array(repeating: 128, count: 1024))

    await #expect(throws: StandInAnalyzer.Error.noContrast) {
      try await analyzer.analyze(flat)
    }
  }

  @Test func aGeneratedImageOfOneGrayLevelCannotBeAnalyzed() async {
    let flat = GeneratedImage.flat(gray: 0.5).render(thumbnailSize)

    await #expect(throws: StandInAnalyzer.Error.noContrast) {
      try await analyzer.analyze(flat)
    }
  }

  @Test func anImageWithOnePixelOneLevelBrighterCanBeAnalyzed() async throws {
    var levels = [UInt8](repeating: 128, count: 1024)
    levels[500] = 129

    let print = try await findings(grayImage(width: 32, height: 32, levels: levels)).featurePrint

    #expect(abs(squaredLength(print) - 1) < 1e-5)
  }

  @Test(arguments: 1...6 as ClosedRange<UInt64>)
  func theAestheticsScoreLiesWithinMinusOneAndOne(seed: UInt64) async throws {
    #expect((-1...1).contains(try await findings(seed: seed).aestheticsScore))
  }

  @Test func anImageHalfBlackAndHalfWhiteHasTheHighestAestheticsScore() async throws {
    let halves = grayImage(
      width: 32, height: 32,
      levels: Array(repeating: 0, count: 512) + Array(repeating: 255, count: 512))

    #expect(try await findings(halves).aestheticsScore == 1)
  }

  @Test func anImageOfLowContrastHasALowerAestheticsScoreThanOneOfHighContrast() async throws {
    let low = grayImage(
      width: 32, height: 32,
      levels: Array(repeating: 120, count: 512) + Array(repeating: 136, count: 512))
    let high = grayImage(
      width: 32, height: 32,
      levels: Array(repeating: 40, count: 512) + Array(repeating: 216, count: 512))

    #expect(try await findings(low).aestheticsScore < findings(high).aestheticsScore)
  }

  @Test(arguments: 1...3 as ClosedRange<UInt64>)
  func anImageIsSharperThanItsBlurredCopy(seed: UInt64) async throws {
    let image = GeneratedImage(seed: seed).render(thumbnailSize)

    #expect(try await findings(image).sharpness > findings(blurred(image)).sharpness)
  }

  /// An image of `flat` pixels at one gray level and the rest each at a level
  /// of its own.
  private func image(withFlatPixels flat: Int) -> CGImage {
    let varied = (0..<(1024 - flat)).map { UInt8(1 + $0 % 255) }
    return grayImage(width: 32, height: 32, levels: Array(repeating: 0, count: flat) + varied)
  }

  @Test func anImageMoreThanHalfOfOneGrayLevelIsAUtilityImage() async throws {
    #expect(try await findings(image(withFlatPixels: 513)).isUtility)
  }

  @Test func anImageHalfOfOneGrayLevelIsNoUtilityImage() async throws {
    #expect(try await !findings(image(withFlatPixels: 512)).isUtility)
  }

  @Test(arguments: 1...6 as ClosedRange<UInt64>)
  func aGeneratedImageIsNoUtilityImage(seed: UInt64) async throws {
    #expect(try await !findings(seed: seed).isUtility)
  }

  @Test func theStandInFindsNoFaceInAGeneratedImage() async throws {
    #expect(try await findings(seed: 1).faceCaptureQuality == nil)
  }
#endif
