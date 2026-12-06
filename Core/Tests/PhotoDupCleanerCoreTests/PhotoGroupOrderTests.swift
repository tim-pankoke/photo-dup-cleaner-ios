// The Library Model under test runs on the Stand-ins, which exist in debug
// builds only.
#if DEBUG
  import PhotoDupCleanerCore
  import Testing

  // The order of the Photo Groups to review (spec 0005, The order in the
  // Library Model): Newest or Most Photos, the Photo Groups to review and the
  // reviewed ones in it, the next to review in it, and the order the store
  // keeps.

  /// A model after a Scan of the photo-groups-of-many-sizes Fixture, on the
  /// store given or a new one in memory, whose Photo Groups are those of
  /// `photoGroupsOfManySizes`, newest first.
  @MainActor
  private func manySizesScanned(store: (any LibraryModelStore)? = nil) async throws
    -> LibraryModel
  {
    let model = try model(of: Fixture.photoGroupsOfManySizes.photos, store: store)
    await model.scan()
    try #require(model.photoGroups.map(\.id) == photoGroupsOfManySizes)
    return model
  }

  @MainActor @Test func beforeTheUserChoosesAnotherTheOrderIsNewestFirst() async throws {
    let model = try await manySizesScanned()

    #expect(model.photoGroupOrder == .newest)
    #expect(model.photoGroupsToReview.map(\.id) == photoGroupsOfManySizes)
  }

  /// The Photo Groups of `photoGroupsOfManySizes` under Most Photos: those of
  /// four Photos, of the fourth and the second Photo, the newer first; that
  /// of three, of the third; and those of two, of the fifth and the first,
  /// the newer first.
  private let manySizesMostPhotosFirst = [1, 3, 2, 0, 4].map { photoGroupsOfManySizes[$0] }

  @MainActor @Test
  func mostPhotosListsThePhotoGroupsToReviewWithTheMostPhotosFirstAndThoseOfAsManyNewestFirst()
    async throws
  {
    let model = try await manySizesScanned()

    model.photoGroupOrder = .mostPhotos

    #expect(model.photoGroupsToReview.map(\.id) == manySizesMostPhotosFirst)
    #expect(model.photoGroupsToReview.map(\.photos.count) == [4, 4, 3, 2, 2])
  }

  @MainActor @Test func newestChosenAgainListsThePhotoGroupsToReviewNewestFirstAgain() async throws
  {
    let model = try await manySizesScanned()
    model.photoGroupOrder = .mostPhotos

    model.photoGroupOrder = .newest

    #expect(model.photoGroupsToReview.map(\.id) == photoGroupsOfManySizes)
  }

  /// The User reviews the first Photo Group of four Photos and that of
  /// three, whichever the order: those left to review keep the order, and
  /// the reviewed ones are newest first, as are all the Photo Groups.
  @MainActor @Test(arguments: PhotoGroupOrder.allCases)
  func theReviewedPhotoGroupsAndAllOfThemStayNewestFirstUnderEitherOrder(order: PhotoGroupOrder)
    async throws
  {
    let model = try await manySizesScanned()
    model.photoGroupOrder = order

    await model.keepAll(photoGroupsOfManySizes[2])
    await model.confirm(photoGroupsOfManySizes[1])

    #expect(model.reviewedPhotoGroups.map(\.id) == [1, 2].map { photoGroupsOfManySizes[$0] })
    #expect(model.photoGroups.map(\.id) == photoGroupsOfManySizes)
    let toReview = order == .newest ? [0, 3, 4] : [3, 0, 4]
    #expect(model.photoGroupsToReview.map(\.id) == toReview.map { photoGroupsOfManySizes[$0] })
  }

  /// After Done on the Photo Group given, by its position in
  /// `photoGroupsOfManySizes`, newest first, the next to review in the
  /// order, by its position there too: under Newest, the next newer; under
  /// Most Photos, after the first of four Photos the second, after that of
  /// three the newer of two, after the older of two, the last, the first;
  /// and after the newer of two the older.
  @MainActor
  @Test(
    arguments: [
      (.newest, 1, 2), (.newest, 4, 0), (.mostPhotos, 1, 3), (.mostPhotos, 2, 0),
      (.mostPhotos, 4, 1), (.mostPhotos, 0, 4),
    ] as [(PhotoGroupOrder, Int, Int)])
  func theNextPhotoGroupToReviewIsTheFirstAfterTheOneReviewedInTheOrderOrElseTheFirstBeforeIt(
    order: PhotoGroupOrder, reviewed: Int, next: Int
  ) async throws {
    let model = try await manySizesScanned()
    model.photoGroupOrder = order

    await model.confirm(photoGroupsOfManySizes[reviewed])

    #expect(
      model.nextPhotoGroupToReview(after: photoGroupsOfManySizes[reviewed])?.id
        == photoGroupsOfManySizes[next])
  }

  @MainActor @Test func underMostPhotosTheNextPhotoGroupToReviewPassesOverThoseReviewed()
    async throws
  {
    let model = try await manySizesScanned()
    model.photoGroupOrder = .mostPhotos
    await model.keepAll(photoGroupsOfManySizes[3])

    await model.confirm(photoGroupsOfManySizes[1])

    #expect(
      model.nextPhotoGroupToReview(after: photoGroupsOfManySizes[1])?.id
        == photoGroupsOfManySizes[2])
  }

  @MainActor @Test func underMostPhotosTheNextPhotoGroupToReviewPastTheLastPassesOverTheFirst()
    async throws
  {
    let model = try await manySizesScanned()
    model.photoGroupOrder = .mostPhotos
    await model.confirm(photoGroupsOfManySizes[1])

    await model.keepAll(photoGroupsOfManySizes[4])

    #expect(
      model.nextPhotoGroupToReview(after: photoGroupsOfManySizes[4])?.id
        == photoGroupsOfManySizes[3])
  }

  @MainActor @Test func underMostPhotosAfterTheLastPhotoGroupToReviewNoneIsNext() async throws {
    let model = try await manySizesScanned()
    model.photoGroupOrder = .mostPhotos
    for photoGroup in photoGroupsOfManySizes.dropFirst() {
      await model.confirm(photoGroup)
    }

    await model.keepAll(photoGroupsOfManySizes[0])

    #expect(model.nextPhotoGroupToReview(after: photoGroupsOfManySizes[0]) == nil)
  }

  /// As where a Scan took Photos from it, or added some, since.
  @MainActor @Test
  func underMostPhotosAfterAPhotoGroupTheModelDoesNotHoldTheNextIsTheFirstLeftToReview()
    async throws
  {
    let model = try await manySizesScanned()
    model.photoGroupOrder = .mostPhotos
    await model.confirm(photoGroupsOfManySizes[1])

    #expect(
      model.nextPhotoGroupToReview(after: ["photo-groups-of-many-sizes-1"])?.id
        == photoGroupsOfManySizes[3])
  }

  @MainActor @Test func theStoreKeepsTheOrderChosenForTheNextLaunch() async throws {
    let store = try SwiftDataStore()
    let scanned = try await manySizesScanned(store: store)
    scanned.photoGroupOrder = .mostPhotos
    await scanned.waitUntilTheStoreKeepsWhatItShows()

    let launched = try model(of: Fixture.photoGroupsOfManySizes.photos, store: store)
    await launched.open()

    #expect(try await store.photoGroupOrder() == .mostPhotos)
    #expect(launched.photoGroupOrder == .mostPhotos)
    #expect(launched.photoGroupsToReview.map(\.id) == manySizesMostPhotosFirst)
  }

  /// A store in memory that holds what a complete Scan of the
  /// photo-groups-of-many-sizes Fixture left in it, under Most Photos.
  @MainActor
  private func storeOfManySizesUnderMostPhotos() async throws -> SwiftDataStore {
    let store = try SwiftDataStore()
    let scanned = try await manySizesScanned(store: store)
    scanned.photoGroupOrder = .mostPhotos
    await scanned.waitUntilTheStoreKeepsWhatItShows()
    return store
  }

  /// So that the list does not show them newest first before it shows them
  /// in the order kept: the Photo Groups the store keeps wait for it.
  @MainActor @Test(.waitLimit)
  func atLaunchThePhotoGroupsTheStoreKeepsShowInTheOrderItKeepsBeforeTheLibraryIsRead()
    async throws
  {
    let store = StoreHeldAfterItsFirstReading(
      try await storeOfManySizesUnderMostPhotos(), holding: .order)
    let library = HeldLibrary(InMemoryPhotoLibrary(Fixture.photoGroupsOfManySizes.photos))
    let launched = LibraryModel(library: library, analyzer: StandInAnalyzer(), store: store)

    let opening = Task { await launched.open() }

    try #require(await eventually { store.isHolding })
    #expect(launched.photoGroups.isEmpty)
    store.letGo()
    try #require(await eventually { !launched.photoGroups.isEmpty })
    #expect(launched.photoGroupOrder == .mostPhotos)
    #expect(launched.photoGroupsToReview.map(\.id) == manySizesMostPhotosFirst)
    #expect(launched.libraryCheck == .checking)
    library.letGo()
    await opening.value
    #expect(launched.photoGroupsToReview.map(\.id) == manySizesMostPhotosFirst)
  }

  /// "Reset to Defaults" on the Settings, after the User changed one.
  @MainActor @Test func aResetOfTheSettingsLeavesTheOrder() async throws {
    let store = try await storeOfManySizesUnderMostPhotos()
    let launched = try model(of: Fixture.photoGroupsOfManySizes.photos, store: store)
    await launched.open()
    launched.settings.grouping.similarityThreshold = 0.25
    await launched.waitUntilTheSettingsApply()

    launched.resetTheSettings()
    await launched.waitUntilTheSettingsApply()

    #expect(launched.settings == Settings())
    #expect(launched.photoGroupOrder == .mostPhotos)
    #expect(launched.photoGroupsToReview.map(\.id) == manySizesMostPhotosFirst)
    #expect(try await store.settings() == Settings())
    #expect(try await store.photoGroupOrder() == .mostPhotos)
  }

  /// A store as the app wrote it once spec 0001 was complete, with the
  /// Analyses that a Scan of the photo-groups-of-many-sizes Fixture makes, of
  /// a version that kept no order, as none did before spec 0005, opened as
  /// the app opens it, which SwiftData's lightweight migration brings up to
  /// date.
  @MainActor
  private func storeOfSpec0001OfManySizes() async throws -> SwiftDataStore {
    let analyses = try await storeScanned(Fixture.photoGroupsOfManySizes.photos).analyses()
    let directory = temporaryDirectory()
    try StoreOfSpec0001.write(
      to: directory, analyses: analyses.map(StoreOfSpec0001.StoredAnalysis.init), decisions: [],
      settings: .init(
        key: "settings", duplicateThreshold: 0.15, similarThreshold: 0.5, timeWindow: 300,
        groupsScreenshots: false, faceQualityWeight: 0.35, sharpnessWeight: 0.25,
        aestheticsWeight: 0.25, pixelCountWeight: 0.15, prefersEditedPhotos: true))
    return try SwiftDataStore(directory: directory)
  }

  @MainActor @Test func aStoreOfAVersionWithoutAnOrderGivesNewest() async throws {
    let launched = try model(
      of: Fixture.photoGroupsOfManySizes.photos, store: try await storeOfSpec0001OfManySizes())

    await launched.open()

    #expect(launched.photoGroupOrder == .newest)
    #expect(launched.photoGroupsToReview.map(\.id) == photoGroupsOfManySizes)
  }

  /// Newest too, the order the model holds until it has read the store's.
  @MainActor @Test(arguments: PhotoGroupOrder.allCases)
  func anOrderChosenBeforeTheModelHasReadTheOneTheStoreKeepsTakesItsPlace(
    chosen: PhotoGroupOrder
  ) async throws {
    let store = try SwiftDataStore()
    try await store.save(chosen == .newest ? PhotoGroupOrder.mostPhotos : .newest)
    let launched = try model(of: Fixture.photoGroupsOfManySizes.photos, store: store)

    launched.photoGroupOrder = chosen
    await launched.open()
    await launched.waitUntilTheStoreKeepsWhatItShows()

    #expect(launched.photoGroupOrder == chosen)
    #expect(try await store.photoGroupOrder() == chosen)
  }

  @MainActor @Test func anOrderTheStoreCannotSaveAppliesAllTheSame() async throws {
    let model = try await manySizesScanned(store: FailingStore())
    await model.open()

    model.photoGroupOrder = .mostPhotos
    await model.waitUntilTheStoreKeepsWhatItShows()

    #expect(model.photoGroupOrder == .mostPhotos)
    #expect(model.photoGroupsToReview.map(\.id) == manySizesMostPhotosFirst)
  }

  /// The User deletes two copies of the fourth Photo in Photos, as the
  /// library check at the next opening finds, and saves them again, as the
  /// next Scan finds: its Photo Group of four Photos holds two, the newest
  /// of those of two, and four again, the first.
  @MainActor @Test func photoGroupsThatChangeTakeTheirPlacesInMostPhotos() async throws {
    let photos = Fixture.photoGroupsOfManySizes.photos
    let (model, library) = try modelAndLibrary(of: photos)
    await model.scan()
    model.photoGroupOrder = .mostPhotos
    let deleted: Set = [
      "photo-groups-of-many-sizes-copy-4-1", "photo-groups-of-many-sizes-copy-4-2",
    ]

    library.change(to: photos.filter { !deleted.contains($0.photo.id) })
    await model.open()

    let fourthLessTwoCopies = photoGroupsOfManySizes[1].filter { !deleted.contains($0) }
    #expect(
      model.photoGroupsToReview.map(\.id) == [
        photoGroupsOfManySizes[3], photoGroupsOfManySizes[2], photoGroupsOfManySizes[0],
        fourthLessTwoCopies, photoGroupsOfManySizes[4],
      ])
    #expect(model.photoGroupsToReview.map(\.photos.count) == [4, 3, 2, 2, 2])

    library.change(to: photos)
    await model.scan()

    #expect(model.photoGroupOrder == .mostPhotos)
    #expect(model.photoGroupsToReview.map(\.id) == manySizesMostPhotosFirst)
  }

  /// The User selected the Photos of the two newest Photo Groups alone, of
  /// the fifth Photo, two Photos, and of the fourth, four.
  @MainActor @Test func underLimitedAccessMostPhotosListsThePhotoGroupsToReviewAsWithFullAccess()
    async throws
  {
    let selected = Set(photoGroupsOfManySizes[0] + photoGroupsOfManySizes[1])
    let model = try model(
      of: Fixture.photoGroupsOfManySizes.photos.map {
        selected.contains($0.photo.id) ? $0.selected() : $0
      }, access: .limited)
    await model.scan()
    try #require(model.photoGroupsToReview.map(\.id) == Array(photoGroupsOfManySizes.prefix(2)))

    model.photoGroupOrder = .mostPhotos

    #expect(
      model.photoGroupsToReview.map(\.id) == [photoGroupsOfManySizes[1], photoGroupsOfManySizes[0]])
  }

  /// The same reviews under either order: the Photo Groups, their Keepers,
  /// what a Deletion deletes and what the store keeps come out alike, newest
  /// first, as under Newest.
  @MainActor @Test func theOrderChangesNothingButTheOrderOfThePhotoGroupsToReview() async throws {
    var outcomes: [PhotoGroupOrder: [String]] = [:]
    for order in PhotoGroupOrder.allCases {
      let store = try SwiftDataStore()
      let model = try await manySizesScanned(store: store)
      model.photoGroupOrder = order
      await model.confirm(photoGroupsOfManySizes[3])
      await model.keepAll(photoGroupsOfManySizes[2])
      await model.confirm(photoGroupsOfManySizes[0])
      await model.waitUntilTheStoreKeepsWhatItShows()
      let stored = try await store.photoGroups()
      let decisions = try await store.decisions()
      outcomes[order] = [
        "\(model.photoGroups.map(\.id))", "\(model.photoGroups.map { $0.keepers.sorted() })",
        "\(model.photosToDelete.map(\.id))", "\(model.photosStaying)",
        "\(stored.map(\.id))", "\(stored.map(\.isReviewed))",
        "\(decisions.map { $0.keepers.sorted() })",
      ]
    }

    #expect(outcomes[.mostPhotos] == outcomes[.newest])
    #expect(outcomes[.newest]?.first == "\(photoGroupsOfManySizes)")
  }

  @MainActor @Test(arguments: PhotoGroupOrder.allCases)
  func withoutAPhotoGroupNoneIsToReviewUnderEitherOrder(order: PhotoGroupOrder) async throws {
    let model = try model(of: Fixture.small.photos)
    await model.scan()

    model.photoGroupOrder = order

    #expect(model.photoGroupsToReview.isEmpty)
    #expect(model.nextPhotoGroupToReview(after: ["small-1", "small-2"]) == nil)
  }
#endif
