// The Library Model under test runs on the Stand-ins, which exist in debug
// builds only.
#if DEBUG
  import PhotoDupCleanerCore
  import Testing

  // The Decisions the User makes on the Clusters of the Library Model (spec
  // 0001, Decisions), mostly on the copies-far-apart Fixture's one Cluster.

  /// The second Photo of the copies-far-apart Fixture, the copied one, at
  /// 4032 × 3024, whose copies are smaller.
  private let copied = "copies-far-apart-2"
  /// Its copy saved again three months later, at 1600 × 1200.
  private let firstCopy = "copies-far-apart-copy-1"
  /// Its copy saved again a year later, at 400 × 300.
  private let secondCopy = "copies-far-apart-copy-2"
  /// The Photos of the copies-far-apart Fixture's one Cluster.
  private let copies: Set<Photo.ID> = [copied, firstCopy, secondCopy]

  /// A model after a Scan of the copies-far-apart Fixture, and its one
  /// Cluster, whose Suggestion keeps the copied Photo alone.
  @MainActor
  private func copiesScanned(store: SwiftDataStore? = nil) async throws -> (
    model: LibraryModel, cluster: Cluster
  ) {
    let model = try model(of: Fixture.copiesFarApart.photos, store: store)
    await model.scan()
    let cluster = try #require(model.clusters.first)
    try #require(Set(cluster.id) == copies)
    try #require(cluster.suggestion.keepers == [copied])
    return (model, cluster)
  }

  @MainActor @Test func tappingAPhotoThatIsNoKeeperMarksItBesideTheSuggestionsKeepers()
    async throws
  {
    let (model, cluster) = try await copiesScanned()

    #expect(await model.toggleKeeper(firstCopy, in: cluster.id) == nil)

    let decided = try #require(model.clusters.first)
    #expect(decided.keepers == [copied, firstCopy])
    #expect(decided.decision == Decision(photoIDs: copies, keepers: [copied, firstCopy]))
  }

  @MainActor @Test func tappingOneOfTwoKeepersUnmarksIt() async throws {
    let (model, cluster) = try await copiesScanned()
    await model.toggleKeeper(firstCopy, in: cluster.id)

    #expect(await model.toggleKeeper(copied, in: cluster.id) == nil)

    let decided = try #require(model.clusters.first)
    #expect(decided.keepers == [firstCopy])
    #expect(decided.decision == Decision(photoIDs: copies, keepers: [firstCopy]))
  }

  @MainActor @Test func theSuggestionsLastKeeperStaysAndNoDecisionIsMade() async throws {
    let store = try SwiftDataStore()
    let (model, cluster) = try await copiesScanned(store: store)

    #expect(await model.toggleKeeper(copied, in: cluster.id) == .lastKeeper)

    #expect(model.clusters == [cluster])
    #expect(try #require(model.clusters.first).keepers == [copied])
    #expect(try await store.decisions() == [])
  }

  @MainActor @Test func theLastKeeperOfADecisionStays() async throws {
    let store = try SwiftDataStore()
    let (model, cluster) = try await copiesScanned(store: store)
    await model.toggleKeeper(firstCopy, in: cluster.id)
    await model.toggleKeeper(copied, in: cluster.id)
    let decided = model.clusters

    #expect(await model.toggleKeeper(firstCopy, in: cluster.id) == .lastKeeper)

    #expect(model.clusters == decided)
    #expect(try #require(model.clusters.first).keepers == [firstCopy])
    #expect(try await store.decisions() == [Decision(photoIDs: copies, keepers: [firstCopy])])
  }

  /// The oldest of the three Clusters of the favorites-and-edited Fixture:
  /// its first Photo, and two copies of it, both marked favorites, which are
  /// its Suggestion's Keepers.
  private let favoriteCopy = "favorites-and-edited-favorite-copy"
  private let smallerFavoriteCopy = "favorites-and-edited-smaller-favorite-copy"
  private let firstPhoto = "favorites-and-edited-1"

  /// A model after a Scan of the favorites-and-edited Fixture, and the
  /// Cluster of its first Photo and the two favorite copies of it.
  @MainActor
  private func favoritesScanned(store: SwiftDataStore? = nil) async throws -> (
    model: LibraryModel, cluster: Cluster
  ) {
    let model = try model(of: Fixture.favoritesAndEdited.photos, store: store)
    await model.scan()
    let cluster = try #require(model.clusters.last)
    try #require(Set(cluster.id) == [favoriteCopy, smallerFavoriteCopy, firstPhoto])
    try #require(cluster.suggestion.keepers == [favoriteCopy, smallerFavoriteCopy])
    return (model, cluster)
  }

  @MainActor @Test func aFavoriteStaysAKeeperThoughItsClusterKeepsAnotherFavorite() async throws {
    let store = try SwiftDataStore()
    let (model, cluster) = try await favoritesScanned(store: store)

    #expect(await model.toggleKeeper(smallerFavoriteCopy, in: cluster.id) == .favorite)

    #expect(model.clusters.last == cluster)
    #expect(try await store.decisions() == [])
  }

  @MainActor @Test func aFavoriteStaysAKeeperWhereADecisionApplies() async throws {
    let (model, cluster) = try await favoritesScanned()
    await model.toggleKeeper(firstPhoto, in: cluster.id)
    let decided = try #require(model.clusters.last)
    try #require(decided.keepers == [favoriteCopy, smallerFavoriteCopy, firstPhoto])

    #expect(await model.toggleKeeper(favoriteCopy, in: cluster.id) == .favorite)

    #expect(model.clusters.last == decided)
  }

  /// The favorite copy of the favorites-and-edited Fixture's second Photo is
  /// its Cluster's one Keeper: as a favorite, its mark stays.
  @MainActor @Test func aFavoriteThatIsItsClustersLastKeeperStaysAsAFavorite() async throws {
    let model = try model(of: Fixture.favoritesAndEdited.photos)
    await model.scan()
    let favorite = "favorites-and-edited-favorite"
    let cluster = try #require(model.clusters.sharingTheMostPhotos(with: [favorite]))
    try #require(cluster.keepers == [favorite])

    #expect(await model.toggleKeeper(favorite, in: cluster.id) == .favorite)
  }

  @MainActor @Test func aDecisionKeepsAPhotoMarkedAFavoriteSinceBesideItsOwnKeepers() async throws {
    let photos = Fixture.copiesFarApart.photos
    let (model, library) = try modelAndLibrary(of: photos)
    await model.scan()
    let cluster = try #require(model.clusters.first)
    await model.toggleKeeper(firstCopy, in: cluster.id)
    await model.toggleKeeper(copied, in: cluster.id)

    // Marked a favorite in Photos, which leaves its Analysis as it is.
    library.change(to: photos.map { $0.photo.id == secondCopy ? $0.changed(isFavorite: true) : $0 })
    await model.scan()

    let decided = try #require(model.clusters.first)
    #expect(decided.decision == Decision(photoIDs: copies, keepers: [firstCopy]))
    #expect(decided.keepers == [firstCopy, secondCopy])
  }

  @MainActor @Test func aDecisionKeepsThePhotoItUnmarkedOnceTheUserMarksItAFavoriteInPhotos()
    async throws
  {
    let store = try SwiftDataStore()
    let (model, cluster) = try await copiesScanned(store: store)
    await model.toggleKeeper(firstCopy, in: cluster.id)
    await model.toggleKeeper(copied, in: cluster.id)

    let launched = try PhotoDupCleanerCoreTests.model(
      of: Fixture.copiesFarApartWithAFavorite.photos, store: store)
    await launched.scan()

    let decided = try #require(launched.clusters.first)
    #expect(decided.decision == Decision(photoIDs: copies, keepers: [firstCopy]))
    #expect(decided.keepers == [copied, firstCopy])
    #expect(!decided.hasChangedSinceItsDecision)
  }

  @MainActor @Test func aDecisionSurvivesANewModelOnTheSameStoreAtLaunch() async throws {
    let store = try SwiftDataStore()
    let (model, cluster) = try await copiesScanned(store: store)
    await model.toggleKeeper(firstCopy, in: cluster.id)

    let launched = try PhotoDupCleanerCoreTests.model(
      of: Fixture.copiesFarApart.photos, store: store)
    await launched.groupThePhotosFromTheStoredAnalyses()

    let decided = try #require(launched.clusters.first)
    #expect(decided.decision == Decision(photoIDs: copies, keepers: [copied, firstCopy]))
    #expect(decided.keepers == [copied, firstCopy])
  }

  @MainActor @Test func aDecisionSurvivesANewModelOnTheSameStoreAndItsScan() async throws {
    let store = try SwiftDataStore()
    let (model, cluster) = try await copiesScanned(store: store)
    await model.toggleKeeper(firstCopy, in: cluster.id)

    let launched = try PhotoDupCleanerCoreTests.model(
      of: Fixture.copiesFarApart.photos, store: store)
    await launched.scan()

    #expect(try #require(launched.clusters.first).keepers == [copied, firstCopy])
  }

  @MainActor @Test func aDecisionSurvivesTheScansOfItsModel() async throws {
    let (model, cluster) = try await copiesScanned()
    await model.toggleKeeper(firstCopy, in: cluster.id)

    await model.scan()

    #expect(try #require(model.clusters.first).keepers == [copied, firstCopy])
  }

  /// The copies-far-apart Fixture's Cluster, decided: its first copy kept
  /// beside the copied Photo; then the library as the User changes it,
  /// scanned again: the model, its library, its store, and the Decision.
  @MainActor
  private func copiesDecided() async throws -> (
    model: LibraryModel, library: InMemoryPhotoLibrary, store: SwiftDataStore, decision: Decision
  ) {
    let store = try SwiftDataStore()
    let (model, library) = try modelAndLibrary(of: Fixture.copiesFarApart.photos, store: store)
    await model.scan()
    let cluster = try #require(model.clusters.first)
    await model.toggleKeeper(firstCopy, in: cluster.id)
    let decision = try #require(model.clusters.first?.decision)
    try #require(decision == Decision(photoIDs: copies, keepers: [copied, firstCopy]))
    return (model, library, store, decision)
  }

  /// The copy that the copies-far-apart-with-another-copy Fixture adds.
  private let thirdCopy = "copies-far-apart-copy-3"

  @MainActor @Test func aCopyAddedAndScannedMarksTheClusterAsChangedSinceItsDecision()
    async throws
  {
    let (model, library, _, _) = try await copiesDecided()

    library.change(to: Fixture.copiesFarApartWithAnotherCopy.photos)
    await model.scan()

    let changed = try #require(model.clusters.first)
    #expect(Set(changed.id) == copies.union([thirdCopy]))
    #expect(changed.hasChangedSinceItsDecision)
    #expect(changed.decision == nil)
    #expect(changed.keepers == changed.suggestion.keepers)
    #expect(changed.keepers == [copied])
  }

  @MainActor @Test func noDecisionIsDeletedBecauseItsClusterChanged() async throws {
    let (model, library, store, decision) = try await copiesDecided()

    library.change(to: Fixture.copiesFarApartWithAnotherCopy.photos)
    await model.scan()

    #expect(try await store.decisions() == [decision])
  }

  @MainActor @Test func theCopyDeletedAndScannedAgainBringsTheDecisionBack() async throws {
    let (model, library, _, decision) = try await copiesDecided()
    library.change(to: Fixture.copiesFarApartWithAnotherCopy.photos)
    await model.scan()

    library.change(to: Fixture.copiesFarApart.photos)
    await model.scan()

    let returned = try #require(model.clusters.first)
    #expect(Set(returned.id) == copies)
    #expect(returned.decision == decision)
    #expect(!returned.hasChangedSinceItsDecision)
    #expect(returned.keepers == [copied, firstCopy])
  }

  @MainActor @Test func theFirstToggleInAChangedClusterStartsFromItsSuggestion() async throws {
    let (model, library, store, decision) = try await copiesDecided()
    library.change(to: Fixture.copiesFarApartWithAnotherCopy.photos)
    await model.scan()
    let changed = try #require(model.clusters.first)

    await model.toggleKeeper(thirdCopy, in: changed.id)

    let decided = try #require(model.clusters.first)
    let newer = Decision(photoIDs: copies.union([thirdCopy]), keepers: [copied, thirdCopy])
    #expect(decided.decision == newer)
    #expect(!decided.hasChangedSinceItsDecision)
    #expect(try await Set(store.decisions()) == [decision, newer])
  }

  @MainActor @Test func eachOfTwoDecisionsThatShareThePhotosAppliesWhileItsClusterHoldsExactlyThem()
    async throws
  {
    let (model, library, _, decision) = try await copiesDecided()
    library.change(to: Fixture.copiesFarApartWithAnotherCopy.photos)
    await model.scan()
    await model.toggleKeeper(thirdCopy, in: try #require(model.clusters.first).id)

    library.change(to: Fixture.copiesFarApart.photos)
    await model.scan()

    #expect(model.clusters.first?.decision == decision)
    #expect(model.clusters.first?.hasChangedSinceItsDecision == false)
  }

  /// The series Fixture's Clusters: its Similar Cluster of four shots, and
  /// its first Photo with its copy, which shares no Photo with the series.
  @MainActor @Test func aClusterThatSharesNoPhotoWithADecisionHasNotChangedSinceOne() async throws {
    let model = try model(of: Fixture.series.photos)
    await model.scan()
    let series = try #require(model.clusters.first)

    await model.toggleKeeper("series-shot-1", in: series.id)

    let copies = try #require(model.clusters.last)
    #expect(model.clusters.first?.decision != nil)
    #expect(copies.decision == nil)
    #expect(!copies.hasChangedSinceItsDecision)
  }

  @MainActor @Test func withoutADecisionNoClusterHasOneOrHasChangedSinceOne() async throws {
    let model = try model(of: Fixture.series.photos)

    await model.scan()

    #expect(model.clusters.count == 2)
    #expect(model.clusters.allSatisfy { $0.decision == nil && !$0.hasChangedSinceItsDecision })
    #expect(model.clusters.allSatisfy { $0.keepers == $0.suggestion.keepers })
  }

  @MainActor @Test func aToggleInAClusterTheModelDoesNotHoldChangesNothing() async throws {
    let store = try SwiftDataStore()
    let (model, cluster) = try await copiesScanned(store: store)

    #expect(await model.toggleKeeper(firstCopy, in: [copied, firstCopy]) == nil)
    #expect(await model.toggleKeeper("copies-far-apart-1", in: cluster.id) == nil)

    #expect(model.clusters == [cluster])
    #expect(try await store.decisions() == [])
  }

  @MainActor @Test(.waitLimit) func whileAScanRunsTheClustersShownTakeTheirDecisions() async throws
  {
    let store = try SwiftDataStore()
    let (model, cluster) = try await copiesScanned(store: store)
    await model.toggleKeeper(firstCopy, in: cluster.id)
    // The next Scan holds before it analyzes the copy the library gains.
    let analyzer = WatchedAnalyzer(letThrough: 0)
    let (launched, library) = try modelAndLibrary(
      of: Fixture.copiesFarApart.photos, analyzer: analyzer, store: store)
    await launched.groupThePhotosFromTheStoredAnalyses()

    library.change(to: Fixture.copiesFarApartWithAnotherCopy.photos)
    let scan = Task { await launched.scan() }
    try #require(await eventually { analyzer.calls > 0 })

    #expect(launched.scanState == .running)
    #expect(launched.clusters.first?.keepers == [copied, firstCopy])
    launched.cancel()
    await scan.value
  }

  @MainActor @Test func aClusterWithoutADecisionKeepsThePhotosItsSuggestionKeepsAndNoOther()
    async throws
  {
    let (_, cluster) = try await copiesScanned()

    #expect(cluster.keeps(copied))
    #expect(!cluster.keeps(firstCopy))
    #expect(!cluster.keeps(secondCopy))
  }

  @MainActor @Test func aClusterKeepsThePhotosItsDecisionKeepsThoughItsSuggestionKeepsAnother()
    async throws
  {
    let (model, cluster) = try await copiesScanned()
    await model.toggleKeeper(firstCopy, in: cluster.id)
    await model.toggleKeeper(copied, in: cluster.id)

    let decided = try #require(model.clusters.first)

    #expect(decided.suggestion.keepers == [copied])
    #expect(!decided.keeps(copied))
    #expect(decided.keeps(firstCopy))
    #expect(!decided.keeps(secondCopy))
  }

  @MainActor @Test func aClusterKeepsNoPhotoThatIsNoneOfItsPhotos() async throws {
    let (_, cluster) = try await copiesScanned()

    #expect(!cluster.keeps("copies-far-apart-1"))
  }

  @MainActor @Test func aClustersPhotosKeepersFirstPutTheKeepersOfItsDecisionAheadInRankOrder()
    async throws
  {
    let (model, cluster) = try await copiesScanned()
    let ranked = cluster.suggestion.rankedPhotos.map(\.id)
    let lastRanked = try #require(ranked.last)
    await model.toggleKeeper(lastRanked, in: cluster.id)
    await model.toggleKeeper(copied, in: cluster.id)

    let decided = try #require(model.clusters.first)

    #expect(decided.keepers == [lastRanked])
    #expect(decided.rankedPhotosKeepersFirst.map(\.id) == [lastRanked] + ranked.dropLast())
  }

  @MainActor @Test func withoutADecisionAClustersPhotosKeepersFirstAreInTheSuggestionsRankOrder()
    async throws
  {
    let model = try model(of: Fixture.favoritesAndEdited.photos)

    await model.scan()

    #expect(model.clusters.count == 3)
    for cluster in model.clusters {
      #expect(cluster.rankedPhotosKeepersFirst == cluster.suggestion.rankedPhotos)
    }
  }

  @MainActor @Test func aDecisionTheStoreCannotSaveAppliesAllTheSame() async throws {
    let model = try model(of: Fixture.copiesFarApart.photos, store: FailingStore())
    await model.scan()
    let cluster = try #require(model.clusters.first)

    #expect(await model.toggleKeeper(firstCopy, in: cluster.id) == nil)

    #expect(try #require(model.clusters.first).keepers == [copied, firstCopy])
  }
#endif
