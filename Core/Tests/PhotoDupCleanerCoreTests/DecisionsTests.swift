// The Library Model under test runs on the Stand-ins, which exist in debug
// builds only.
#if DEBUG
  import PhotoDupCleanerCore
  import Testing

  // The Decisions the User makes on the Photo Groups of the Library Model
  // (spec 0001, Decisions), mostly on the copies-far-apart Fixture's one
  // Photo Group.

  /// The second Photo of the copies-far-apart Fixture, the copied one, at
  /// 4032 × 3024, whose copies are smaller.
  private let copied = "copies-far-apart-2"
  /// Its copy saved again three months later, at 1600 × 1200.
  private let firstCopy = "copies-far-apart-copy-1"
  /// Its copy saved again a year later, at 400 × 300.
  private let secondCopy = "copies-far-apart-copy-2"
  /// The Photos of the copies-far-apart Fixture's one Photo Group.
  private let copies: Set<Photo.ID> = [copied, firstCopy, secondCopy]

  /// A model after a Scan of the copies-far-apart Fixture, and its one
  /// Photo Group, whose Suggestion keeps the copied Photo alone.
  @MainActor
  private func copiesScanned(store: SwiftDataStore? = nil) async throws -> (
    model: LibraryModel, photoGroup: PhotoGroup
  ) {
    let model = try model(of: Fixture.copiesFarApart.photos, store: store)
    await model.scan()
    let photoGroup = try #require(model.photoGroups.first)
    try #require(Set(photoGroup.id) == copies)
    try #require(photoGroup.suggestion.keepers == [copied])
    return (model, photoGroup)
  }

  @MainActor @Test func tappingAPhotoThatIsNoKeeperMarksItBesideTheSuggestionsKeepers()
    async throws
  {
    let (model, photoGroup) = try await copiesScanned()

    #expect(await model.toggleKeeper(firstCopy, in: photoGroup.id) == nil)

    let decided = try #require(model.photoGroups.first)
    #expect(decided.keepers == [copied, firstCopy])
    #expect(decided.decision == Decision(photoIDs: copies, keepers: [copied, firstCopy]))
  }

  @MainActor @Test func tappingOneOfTwoKeepersUnmarksIt() async throws {
    let (model, photoGroup) = try await copiesScanned()
    await model.toggleKeeper(firstCopy, in: photoGroup.id)

    #expect(await model.toggleKeeper(copied, in: photoGroup.id) == nil)

    let decided = try #require(model.photoGroups.first)
    #expect(decided.keepers == [firstCopy])
    #expect(decided.decision == Decision(photoIDs: copies, keepers: [firstCopy]))
  }

  @MainActor @Test func theSuggestionsLastKeeperStaysAndNoDecisionIsMade() async throws {
    let store = try SwiftDataStore()
    let (model, photoGroup) = try await copiesScanned(store: store)

    #expect(await model.toggleKeeper(copied, in: photoGroup.id) == .lastKeeper)

    #expect(model.photoGroups == [photoGroup])
    #expect(try #require(model.photoGroups.first).keepers == [copied])
    #expect(try await store.decisions() == [])
  }

  @MainActor @Test func theLastKeeperOfADecisionStays() async throws {
    let store = try SwiftDataStore()
    let (model, photoGroup) = try await copiesScanned(store: store)
    await model.toggleKeeper(firstCopy, in: photoGroup.id)
    await model.toggleKeeper(copied, in: photoGroup.id)
    let decided = model.photoGroups

    #expect(await model.toggleKeeper(firstCopy, in: photoGroup.id) == .lastKeeper)

    #expect(model.photoGroups == decided)
    #expect(try #require(model.photoGroups.first).keepers == [firstCopy])
    #expect(try await store.decisions() == [Decision(photoIDs: copies, keepers: [firstCopy])])
  }

  /// The oldest of the three Photo Groups of the favorites-and-edited
  /// Fixture: its first Photo, and two copies of it, both marked favorites,
  /// which are its Suggestion's Keepers.
  private let favoriteCopy = "favorites-and-edited-favorite-copy"
  private let smallerFavoriteCopy = "favorites-and-edited-smaller-favorite-copy"
  private let firstPhoto = "favorites-and-edited-1"

  /// A model after a Scan of the favorites-and-edited Fixture, and the
  /// Photo Group of its first Photo and the two favorite copies of it.
  @MainActor
  private func favoritesScanned(store: SwiftDataStore? = nil) async throws -> (
    model: LibraryModel, photoGroup: PhotoGroup
  ) {
    let model = try model(of: Fixture.favoritesAndEdited.photos, store: store)
    await model.scan()
    // The second of its three Photo Groups, newest first.
    let photoGroup = try #require(model.photoGroups.count == 3 ? model.photoGroups[1] : nil)
    try #require(Set(photoGroup.id) == [favoriteCopy, smallerFavoriteCopy, firstPhoto])
    try #require(photoGroup.suggestion.keepers == [favoriteCopy, smallerFavoriteCopy])
    return (model, photoGroup)
  }

  @MainActor @Test func aFavoriteStaysAKeeperThoughItsPhotoGroupKeepsAnotherFavorite() async throws
  {
    let store = try SwiftDataStore()
    let (model, photoGroup) = try await favoritesScanned(store: store)

    #expect(await model.toggleKeeper(smallerFavoriteCopy, in: photoGroup.id) == .favorite)

    #expect(model.photoGroups[1] == photoGroup)
    #expect(try await store.decisions() == [])
  }

  @MainActor @Test func aFavoriteStaysAKeeperWhereADecisionApplies() async throws {
    let (model, photoGroup) = try await favoritesScanned()
    await model.toggleKeeper(firstPhoto, in: photoGroup.id)
    let decided = model.photoGroups[1]
    try #require(decided.keepers == [favoriteCopy, smallerFavoriteCopy, firstPhoto])

    #expect(await model.toggleKeeper(favoriteCopy, in: photoGroup.id) == .favorite)

    #expect(model.photoGroups[1] == decided)
  }

  /// The favorite copy of the favorites-and-edited Fixture's second Photo is
  /// its Photo Group's one Keeper: as a favorite, its mark stays.
  @MainActor @Test func aFavoriteThatIsItsPhotoGroupsLastKeeperStaysAsAFavorite() async throws {
    let model = try model(of: Fixture.favoritesAndEdited.photos)
    await model.scan()
    let favorite = "favorites-and-edited-favorite"
    let photoGroup = try #require(model.photoGroups.sharingTheMostPhotos(with: [favorite]))
    try #require(photoGroup.keepers == [favorite])

    #expect(await model.toggleKeeper(favorite, in: photoGroup.id) == .favorite)
  }

  @MainActor @Test func aDecisionKeepsAPhotoMarkedAFavoriteSinceBesideItsOwnKeepers() async throws {
    let photos = Fixture.copiesFarApart.photos
    let (model, library) = try modelAndLibrary(of: photos)
    await model.scan()
    let photoGroup = try #require(model.photoGroups.first)
    await model.toggleKeeper(firstCopy, in: photoGroup.id)
    await model.toggleKeeper(copied, in: photoGroup.id)

    // Marked a favorite in Photos, which leaves its Analysis as it is.
    library.change(to: photos.map { $0.photo.id == secondCopy ? $0.changed(isFavorite: true) : $0 })
    await model.scan()

    let decided = try #require(model.photoGroups.first)
    #expect(decided.decision == Decision(photoIDs: copies, keepers: [firstCopy]))
    #expect(decided.keepers == [firstCopy, secondCopy])
  }

  @MainActor @Test func aDecisionKeepsThePhotoItUnmarkedOnceTheUserMarksItAFavoriteInPhotos()
    async throws
  {
    let store = try SwiftDataStore()
    let (model, photoGroup) = try await copiesScanned(store: store)
    await model.toggleKeeper(firstCopy, in: photoGroup.id)
    await model.toggleKeeper(copied, in: photoGroup.id)

    let launched = try PhotoDupCleanerCoreTests.model(
      of: Fixture.copiesFarApartWithAFavorite.photos, store: store)
    await launched.scan()

    let decided = try #require(launched.photoGroups.first)
    #expect(decided.decision == Decision(photoIDs: copies, keepers: [firstCopy]))
    #expect(decided.keepers == [copied, firstCopy])
    #expect(!decided.hasChangedSinceItsDecision)
  }

  @MainActor @Test func aDecisionSurvivesANewModelOnTheSameStoreAtLaunch() async throws {
    let store = try SwiftDataStore()
    let (model, photoGroup) = try await copiesScanned(store: store)
    await model.toggleKeeper(firstCopy, in: photoGroup.id)

    let launched = try PhotoDupCleanerCoreTests.model(
      of: Fixture.copiesFarApart.photos, store: store)
    await launched.open()

    let decided = try #require(launched.photoGroups.first)
    #expect(decided.decision == Decision(photoIDs: copies, keepers: [copied, firstCopy]))
    #expect(decided.keepers == [copied, firstCopy])
  }

  @MainActor @Test func aDecisionSurvivesANewModelOnTheSameStoreAndItsScan() async throws {
    let store = try SwiftDataStore()
    let (model, photoGroup) = try await copiesScanned(store: store)
    await model.toggleKeeper(firstCopy, in: photoGroup.id)

    let launched = try PhotoDupCleanerCoreTests.model(
      of: Fixture.copiesFarApart.photos, store: store)
    await launched.scan()

    #expect(try #require(launched.photoGroups.first).keepers == [copied, firstCopy])
  }

  @MainActor @Test func aDecisionSurvivesTheScansOfItsModel() async throws {
    let (model, photoGroup) = try await copiesScanned()
    await model.toggleKeeper(firstCopy, in: photoGroup.id)

    await model.scan()

    #expect(try #require(model.photoGroups.first).keepers == [copied, firstCopy])
  }

  /// The copies-far-apart Fixture's Photo Group, decided: its first copy kept
  /// beside the copied Photo; then the library as the User changes it,
  /// scanned again: the model, its library, its store, and the Decision.
  @MainActor
  private func copiesDecided() async throws -> (
    model: LibraryModel, library: InMemoryPhotoLibrary, store: SwiftDataStore, decision: Decision
  ) {
    let store = try SwiftDataStore()
    let (model, library) = try modelAndLibrary(of: Fixture.copiesFarApart.photos, store: store)
    await model.scan()
    let photoGroup = try #require(model.photoGroups.first)
    await model.toggleKeeper(firstCopy, in: photoGroup.id)
    let decision = try #require(model.photoGroups.first?.decision)
    try #require(decision == Decision(photoIDs: copies, keepers: [copied, firstCopy]))
    return (model, library, store, decision)
  }

  /// The copy that the copies-far-apart-with-another-copy Fixture adds.
  private let thirdCopy = "copies-far-apart-copy-3"

  @MainActor @Test func aCopyAddedAndScannedMarksThePhotoGroupAsChangedSinceItsDecision()
    async throws
  {
    let (model, library, _, _) = try await copiesDecided()

    library.change(to: Fixture.copiesFarApartWithAnotherCopy.photos)
    await model.scan()

    let changed = try #require(model.photoGroups.first)
    #expect(Set(changed.id) == copies.union([thirdCopy]))
    #expect(changed.hasChangedSinceItsDecision)
    #expect(changed.decision == nil)
    #expect(changed.keepers == changed.suggestion.keepers)
    #expect(changed.keepers == [copied])
  }

  @MainActor @Test func noDecisionIsDeletedBecauseItsPhotoGroupChanged() async throws {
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

    let returned = try #require(model.photoGroups.first)
    #expect(Set(returned.id) == copies)
    #expect(returned.decision == decision)
    #expect(!returned.hasChangedSinceItsDecision)
    #expect(returned.keepers == [copied, firstCopy])
  }

  @MainActor @Test func theFirstToggleInAChangedPhotoGroupStartsFromItsSuggestion() async throws {
    let (model, library, store, decision) = try await copiesDecided()
    library.change(to: Fixture.copiesFarApartWithAnotherCopy.photos)
    await model.scan()
    let changed = try #require(model.photoGroups.first)

    await model.toggleKeeper(thirdCopy, in: changed.id)

    let decided = try #require(model.photoGroups.first)
    let newer = Decision(photoIDs: copies.union([thirdCopy]), keepers: [copied, thirdCopy])
    #expect(decided.decision == newer)
    #expect(!decided.hasChangedSinceItsDecision)
    #expect(try await Set(store.decisions()) == [decision, newer])
  }

  @MainActor @Test
  func eachOfTwoDecisionsThatShareThePhotosAppliesWhileItsPhotoGroupHoldsExactlyThem()
    async throws
  {
    let (model, library, _, decision) = try await copiesDecided()
    library.change(to: Fixture.copiesFarApartWithAnotherCopy.photos)
    await model.scan()
    await model.toggleKeeper(thirdCopy, in: try #require(model.photoGroups.first).id)

    library.change(to: Fixture.copiesFarApart.photos)
    await model.scan()

    #expect(model.photoGroups.first?.decision == decision)
    #expect(model.photoGroups.first?.hasChangedSinceItsDecision == false)
  }

  /// The series Fixture's Photo Groups, newest first: its first Photo with
  /// its copy, which shares no Photo with the series, and its Photo Group of
  /// four shots.
  @MainActor @Test func aPhotoGroupThatSharesNoPhotoWithADecisionHasNotChangedSinceOne()
    async throws
  {
    let model = try model(of: Fixture.series.photos)
    await model.scan()
    let series = try #require(model.photoGroups.last)

    await model.toggleKeeper("series-shot-1", in: series.id)

    let copies = try #require(model.photoGroups.first)
    #expect(model.photoGroups.last?.decision != nil)
    #expect(copies.decision == nil)
    #expect(!copies.hasChangedSinceItsDecision)
  }

  @MainActor @Test func withoutADecisionNoPhotoGroupHasOneOrHasChangedSinceOne() async throws {
    let model = try model(of: Fixture.series.photos)

    await model.scan()

    #expect(model.photoGroups.count == 2)
    #expect(model.photoGroups.allSatisfy { $0.decision == nil && !$0.hasChangedSinceItsDecision })
    #expect(model.photoGroups.allSatisfy { $0.keepers == $0.suggestion.keepers })
  }

  @MainActor @Test func aToggleInAPhotoGroupTheModelDoesNotHoldChangesNothing() async throws {
    let store = try SwiftDataStore()
    let (model, photoGroup) = try await copiesScanned(store: store)

    #expect(await model.toggleKeeper(firstCopy, in: [copied, firstCopy]) == nil)
    #expect(await model.toggleKeeper("copies-far-apart-1", in: photoGroup.id) == nil)

    #expect(model.photoGroups == [photoGroup])
    #expect(try await store.decisions() == [])
  }

  @MainActor @Test(.waitLimit) func whileAScanRunsThePhotoGroupsShownTakeTheirDecisions()
    async throws
  {
    let store = try SwiftDataStore()
    let (model, photoGroup) = try await copiesScanned(store: store)
    await model.toggleKeeper(firstCopy, in: photoGroup.id)
    // The next Scan holds before it analyzes the copy the library gains.
    let analyzer = WatchedAnalyzer(letThrough: 0)
    let (launched, library) = try modelAndLibrary(
      of: Fixture.copiesFarApart.photos, analyzer: analyzer, store: store)
    await launched.open()

    library.change(to: Fixture.copiesFarApartWithAnotherCopy.photos)
    let scan = Task { await launched.scan() }
    try #require(await eventually { analyzer.calls > 0 })

    #expect(launched.scanState == .running)
    #expect(launched.photoGroups.first?.keepers == [copied, firstCopy])
    launched.cancel()
    await scan.value
  }

  @MainActor @Test func aPhotoGroupWithoutADecisionKeepsThePhotosItsSuggestionKeepsAndNoOther()
    async throws
  {
    let (_, photoGroup) = try await copiesScanned()

    #expect(photoGroup.keeps(copied))
    #expect(!photoGroup.keeps(firstCopy))
    #expect(!photoGroup.keeps(secondCopy))
  }

  @MainActor @Test func aPhotoGroupKeepsThePhotosItsDecisionKeepsThoughItsSuggestionKeepsAnother()
    async throws
  {
    let (model, photoGroup) = try await copiesScanned()
    await model.toggleKeeper(firstCopy, in: photoGroup.id)
    await model.toggleKeeper(copied, in: photoGroup.id)

    let decided = try #require(model.photoGroups.first)

    #expect(decided.suggestion.keepers == [copied])
    #expect(!decided.keeps(copied))
    #expect(decided.keeps(firstCopy))
    #expect(!decided.keeps(secondCopy))
  }

  @MainActor @Test func aPhotoGroupKeepsNoPhotoThatIsNoneOfItsPhotos() async throws {
    let (_, photoGroup) = try await copiesScanned()

    #expect(!photoGroup.keeps("copies-far-apart-1"))
  }

  @MainActor @Test func aPhotoGroupsPhotosKeepersFirstPutTheKeepersOfItsDecisionAheadInRankOrder()
    async throws
  {
    let (model, photoGroup) = try await copiesScanned()
    let ranked = photoGroup.suggestion.rankedPhotos.map(\.id)
    let lastRanked = try #require(ranked.last)
    await model.toggleKeeper(lastRanked, in: photoGroup.id)
    await model.toggleKeeper(copied, in: photoGroup.id)

    let decided = try #require(model.photoGroups.first)

    #expect(decided.keepers == [lastRanked])
    #expect(decided.rankedPhotosKeepersFirst.map(\.id) == [lastRanked] + ranked.dropLast())
  }

  @MainActor @Test func withoutADecisionAPhotoGroupsPhotosKeepersFirstAreInTheSuggestionsRankOrder()
    async throws
  {
    let model = try model(of: Fixture.favoritesAndEdited.photos)

    await model.scan()

    #expect(model.photoGroups.count == 3)
    for photoGroup in model.photoGroups {
      #expect(photoGroup.rankedPhotosKeepersFirst == photoGroup.suggestion.rankedPhotos)
    }
  }

  @MainActor @Test func aDecisionTheStoreCannotSaveAppliesAllTheSame() async throws {
    let model = try model(of: Fixture.copiesFarApart.photos, store: FailingStore())
    await model.scan()
    let photoGroup = try #require(model.photoGroups.first)

    #expect(await model.toggleKeeper(firstCopy, in: photoGroup.id) == nil)

    #expect(try #require(model.photoGroups.first).keepers == [copied, firstCopy])
  }

  // The pop of the Keep mark and its selection haptic (spec 0006, The Keep
  // mark) are driven by the toggles that change a Keep mark, which the model
  // records with the Photo whose mark each changed.

  @MainActor @Test func eachToggleThatChangesAKeepMarkIsRecordedWithItsPhoto() async throws {
    let (model, photoGroup) = try await copiesScanned()
    #expect(model.lastKeepMarkToggle == nil)

    await model.toggleKeeper(firstCopy, in: photoGroup.id)

    #expect(model.lastKeepMarkToggle?.photo == firstCopy)
    #expect(model.lastKeepMarkToggle?.count == 1)
    // One of two Keepers, unmarked.
    await model.toggleKeeper(firstCopy, in: photoGroup.id)
    #expect(model.lastKeepMarkToggle?.photo == firstCopy)
    #expect(model.lastKeepMarkToggle?.count == 2)
    await model.toggleKeeper(secondCopy, in: photoGroup.id)
    #expect(model.lastKeepMarkToggle?.photo == secondCopy)
    #expect(model.lastKeepMarkToggle?.count == 3)
  }

  /// The mark of the last Keeper stays, and so neither pops nor gives a
  /// haptic, before any toggle and after one alike.
  @MainActor @Test func aToggleOfTheLastKeeperLeavesTheLastKeepMarkToggleAsItIs() async throws {
    let (model, photoGroup) = try await copiesScanned()

    #expect(await model.toggleKeeper(copied, in: photoGroup.id) == .lastKeeper)

    #expect(model.lastKeepMarkToggle == nil)
    await model.toggleKeeper(firstCopy, in: photoGroup.id)
    await model.toggleKeeper(copied, in: photoGroup.id)
    try #require(model.lastKeepMarkToggle?.count == 2)
    #expect(await model.toggleKeeper(firstCopy, in: photoGroup.id) == .lastKeeper)
    #expect(model.lastKeepMarkToggle?.photo == copied)
    #expect(model.lastKeepMarkToggle?.count == 2)
  }

  @MainActor @Test func aToggleOfAFavoriteLeavesTheLastKeepMarkToggleAsItIs() async throws {
    let (model, photoGroup) = try await favoritesScanned()

    #expect(await model.toggleKeeper(favoriteCopy, in: photoGroup.id) == .favorite)

    #expect(model.lastKeepMarkToggle == nil)
    await model.toggleKeeper(firstPhoto, in: photoGroup.id)
    #expect(await model.toggleKeeper(smallerFavoriteCopy, in: photoGroup.id) == .favorite)
    #expect(model.lastKeepMarkToggle?.photo == firstPhoto)
    #expect(model.lastKeepMarkToggle?.count == 1)
  }

  /// Keep All changes the marks of the Photos that were no Keepers, and
  /// Done reviews: neither is a toggle, so no mark pops, and the success
  /// haptic of the review plays alone (spec 0006, Reviewing). Nor does a
  /// toggle on a Photo Group the model does not hold, or of a Photo that is
  /// none of its Photos, which changes nothing.
  @MainActor @Test func doneKeepAllAndAToggleThatChangesNothingLeaveTheLastKeepMarkToggleAsItIs()
    async throws
  {
    let (model, photoGroup) = try await copiesScanned()

    await model.keepAll(photoGroup.id)
    await model.confirm(photoGroup.id)
    await model.toggleKeeper(firstCopy, in: [copied, firstCopy])
    await model.toggleKeeper("copies-far-apart-1", in: photoGroup.id)

    try #require(model.photoGroups.first?.keepers == copies)
    #expect(model.lastKeepMarkToggle == nil)
  }

  @MainActor @Test func aToggleWhoseDecisionTheStoreCannotSaveIsRecordedAllTheSame() async throws {
    let model = try model(of: Fixture.copiesFarApart.photos, store: FailingStore())
    await model.scan()
    let photoGroup = try #require(model.photoGroups.first)

    await model.toggleKeeper(firstCopy, in: photoGroup.id)

    #expect(model.lastKeepMarkToggle?.photo == firstCopy)
    #expect(model.lastKeepMarkToggle?.count == 1)
  }
#endif
