// Vision gives no usable results in the simulator (ADR 0003), so these tests
// run under `swift test` on the Mac only, never in the simulator. Their images
// are generated with Core Graphics (`GeneratedImage`, `Drawing`,
// `TestImages.swift`), which only debug builds hold.
#if DEBUG && os(macOS)
  import CoreGraphics
  import PhotoDupCleanerCore
  import Testing
  import Vision

  private let analyzer = VisionAnalyzer()
  /// The size of a Photo from an iPhone's camera, and of the generated Photos.
  private let photoSize = PixelSize(width: 4032, height: 3024)
  private let thumbnailSize = photoSize.thumbnailSize

  /// An image at a Photo's size. The copies of a Photo are made of it at that
  /// size, and the analyzer sees each one's thumbnail, as a Scan does. A copy
  /// at half size, 2016 × 1512, so has a thumbnail of 512 × 384, as its image
  /// has. Where Vision sees a copy at its own size instead, the copy lies
  /// farther away, mostly beyond the default Duplicate threshold: a half-size
  /// or a JPEG 0.9 copy of an image of 512 × 384
  /// (`docs/research/vision-photokit-swiftdata-in-tests.md`).
  private func image(seed: UInt64) -> CGImage {
    GeneratedImage(seed: seed).render(photoSize)
  }

  private func halfSize(_ image: CGImage) -> CGImage {
    resized(image, width: image.width / 2, height: image.height / 2)
  }

  /// The Distance of the two images' thumbnails, as the app computes it from
  /// the feature prints the analyzer finds.
  private func distance(_ image: CGImage, _ other: CGImage) async throws -> Distance {
    let print = try await analyzer.analyze(thumbnail(of: image)).featurePrint
    return print.distance(to: try await analyzer.analyze(thumbnail(of: other)).featurePrint)
  }

  /// The distance of the two images' thumbnails, as Vision computes it from
  /// its own observations, with `FeaturePrintObservation.distance(to:)`, at
  /// the revision the analyzer pins.
  private func visionsDistance(_ image: CGImage, _ other: CGImage) async throws -> Double {
    let request = VisionAnalyzer.featurePrintRequest
    return try await request.perform(on: thumbnail(of: image))
      .distance(to: request.perform(on: thumbnail(of: other)))
  }

  /// What a pair's second image is, made from the first.
  enum Counterpart: CaseIterable, Sendable {
    case jpegCopy
    case halfSizeCopy
    case differentImage

    func image(from image: CGImage) -> CGImage {
      switch self {
      case .jpegCopy: PhotoDupCleanerCoreTests.jpegCopy(image, quality: 0.9)
      case .halfSizeCopy: halfSize(image)
      case .differentImage: Drawing.landscape.render(photoSize)
      }
    }
  }

  struct VisionAnalyzerTests {
    @Test func theFeaturePrintIsSevenHundredSixtyEightFloats() async throws {
      let thumbnail = thumbnail(of: image(seed: 1))

      let print = try await analyzer.analyze(thumbnail).featurePrint
      let observation = try await VisionAnalyzer.featurePrintRequest.perform(on: thumbnail)

      #expect(print.numbers.count == 768)
      #expect(observation.elementType == .float)
    }

    @Test(arguments: Counterpart.allCases)
    func theAppsDistanceOfTwoFeaturePrintsIsVisionsOwn(counterpart: Counterpart) async throws {
      let one = image(seed: 1)
      let other = counterpart.image(from: one)

      let appsDistance = Double(try await distance(one, other).value)

      #expect(abs(appsDistance - (try await visionsDistance(one, other))) < 1e-4)
    }

    @Test func theDistancesTheAppKeepsOfTheAnalyzersFeaturePrintsAreVisionsOwn() async throws {
      let one = image(seed: 1)
      let images = [one] + Counterpart.allCases.map { $0.image(from: one) }
      var analyses: [Analysis] = []
      var observations: [Photo.ID: FeaturePrintObservation] = [:]
      for (index, image) in images.enumerated() {
        let photoID = "photo-\(index + 1)"
        let thumbnail = thumbnail(of: image)
        analyses.append(analysis(of: photoID, findings: try await analyzer.analyze(thumbnail)))
        observations[photoID] = try await VisionAnalyzer.featurePrintRequest.perform(on: thumbnail)
      }

      // Without a limit, so that every pair is kept.
      let pairs = PhotoPair.pairs(of: analyses, atMost: Distance(.infinity))

      #expect(pairs.count == 6)
      for pair in pairs {
        let first = try #require(observations[pair.first])
        let second = try #require(observations[pair.second])
        #expect(abs(Double(pair.distance.value) - (try first.distance(to: second))) < 1e-4)
      }
    }

    @Test func anImageAndItsCopyAreAtDistanceZero() async throws {
      #expect(try await distance(image(seed: 1), image(seed: 1)) == 0)
    }

    @Test(arguments: 1...3 as ClosedRange<UInt64>)
    func anImageAndItsJPEGCopyAtQualityNinetyAreCloserThanTheDuplicateThreshold(seed: UInt64)
      async throws
    {
      let image = image(seed: seed)

      #expect(
        try await distance(image, jpegCopy(image, quality: 0.9)) < DefaultThreshold.duplicate)
    }

    @Test(arguments: 1...3 as ClosedRange<UInt64>)
    func anImageAndItsCopyAtHalfSizeAreCloserThanTheDuplicateThreshold(seed: UInt64)
      async throws
    {
      let image = image(seed: seed)

      #expect(try await distance(image, halfSize(image)) < DefaultThreshold.duplicate)
    }

    @Test(arguments: pairs(of: Drawing.allCases))
    func twoDifferentImagesAreFartherApartThanTheSimilarThreshold(
      drawing: Drawing, other: Drawing
    ) async throws {
      #expect(
        try await distance(drawing.render(thumbnailSize), other.render(thumbnailSize))
          > DefaultThreshold.similar)
    }

    @Test(arguments: Drawing.allCases)
    func theAestheticsScoreLiesWithinMinusOneAndOne(drawing: Drawing) async throws {
      let score = try await analyzer.analyze(drawing.render(thumbnailSize)).aestheticsScore

      #expect((-1...1).contains(score))
    }

    @Test(arguments: Drawing.allCases)
    func theAestheticsScoreIsVisionsOverallScoreAsItIs(drawing: Drawing) async throws {
      let thumbnail = drawing.render(thumbnailSize)

      let score = try await analyzer.analyze(thumbnail).aestheticsScore

      #expect(
        score
          == (try await VisionAnalyzer.aestheticsRequest.perform(on: thumbnail)).overallScore)
    }

    @Test func aPageOfTextIsAUtilityImage() async throws {
      #expect(try await analyzer.analyze(Drawing.page.render(thumbnailSize)).isUtility)
    }

    @Test(arguments: [Drawing.landscape, .shapes])
    func aDrawnSceneIsNoUtilityImage(drawing: Drawing) async throws {
      #expect(try await !analyzer.analyze(drawing.render(thumbnailSize)).isUtility)
    }

    /// Vision finds no face in a generated image, not even in a drawn one
    /// (`docs/research/vision-photokit-swiftdata-in-tests.md`).
    @Test(arguments: Drawing.allCases)
    func anImageWithoutAFaceHasNoFaceCaptureQuality(drawing: Drawing) async throws {
      #expect(
        try await analyzer.analyze(drawing.render(thumbnailSize)).faceCaptureQuality == nil)
    }

    @Test(arguments: 1...3 as ClosedRange<UInt64>)
    func anImageIsSharperThanItsBlurredCopy(seed: UInt64) async throws {
      let thumbnail = thumbnail(of: image(seed: seed))

      #expect(
        try await analyzer.analyze(thumbnail).sharpness
          > analyzer.analyze(blurred(thumbnail)).sharpness)
    }

    /// Columns one pixel wide, black and white by turns, from black. On gray
    /// levels from 0 to 1, the Laplacian of an inner pixel is +2 where it is
    /// black, between two white neighbours and two black ones, and -2 where
    /// it is white.
    private func alternatingColumns(width: Int, height: Int) -> CGImage {
      grayImage(
        width: width, height: height,
        levels: (0..<(width * height)).map { ($0 % width).isMultiple(of: 2) ? 0 : 255 })
    }

    @Test func theSharpnessOfAlternatingColumnsIsFour() async throws {
      // 62 inner columns, half of them black and half white: the mean
      // Laplacian is 0, and its variance 2².
      let sharpness = try await analyzer.analyze(alternatingColumns(width: 64, height: 64))
        .sharpness

      #expect(abs(sharpness - 4) < 1e-5)
    }

    @Test func theSharpnessOfAlternatingColumnsOfAnOddWidthCountsTheInnerColumnsOnly()
      async throws
    {
      // 61 inner columns, 30 black and 31 white: the mean Laplacian is
      // -2/61, and its variance 4 - 4/3721.
      let sharpness = try await analyzer.analyze(alternatingColumns(width: 63, height: 64))
        .sharpness

      #expect(abs(sharpness - 14_880 / 3_721) < 1e-5)
    }

    @Test func theSmallestImageWithTwoInnerPixelsHasTheVarianceOfTheirLaplacians() async throws {
      // A white pixel at the second column of the middle row, the rest black:
      // the inner pixels' Laplacians are -4 at the white one and 1 beside it,
      // around their mean of -1.5, so their variance is 2.5².
      let image = grayImage(width: 4, height: 3, levels: [0, 0, 0, 0, 0, 255, 0, 0, 0, 0, 0, 0])

      #expect(abs(try await analyzer.analyze(image).sharpness - 6.25) < 1e-5)
    }

    @Test(arguments: [(2, 3), (3, 2)])
    func anImageWithoutInnerPixelsHasASharpnessOfZero(width: Int, height: Int) async throws {
      let levels = (0..<(width * height)).map { UInt8($0.isMultiple(of: 2) ? 0 : 255) }

      #expect(
        try await analyzer.analyze(grayImage(width: width, height: height, levels: levels))
          .sharpness == 0)
    }

    @Test func anImageOfOneGrayLevelHasASharpnessOfZero() async throws {
      let flat = grayImage(width: 64, height: 64, levels: Array(repeating: 128, count: 4096))

      #expect(try await analyzer.analyze(flat).sharpness == 0)
    }

    /// The Distance of every pair of the Analyses' feature prints, in order.
    private func distances(_ analyses: [Analysis]) -> [Distance] {
      pairs(of: analyses).map { $0.findings.featurePrint.distance(to: $1.findings.featurePrint) }
    }

    @Test func anAnalysisLoadedFromTheStoreGivesTheSameDistances() async throws {
      let photo = image(seed: 1)
      var analyses: [Analysis] = []
      for (photoID, image) in [
        ("photo", photo), ("jpeg-copy", jpegCopy(photo, quality: 0.9)),
        ("different", Drawing.landscape.render(photoSize)),
      ] {
        analyses.append(
          analysis(of: photoID, findings: try await analyzer.analyze(thumbnail(of: image))))
      }
      let directory = temporaryDirectory()

      try await SwiftDataStore(directory: directory).save(analyses)
      let loaded = try await SwiftDataStore(directory: directory).analyses()

      // The store hands its Analyses out in the order of their identifiers.
      #expect(loaded.map(\.photoID) == ["different", "jpeg-copy", "photo"])
      #expect(distances(loaded) == distances(analyses.sorted { $0.photoID < $1.photoID }))
    }
  }
#endif
