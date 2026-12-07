// The Library Model under test runs on the Stand-ins, which exist in debug
// builds only.
#if DEBUG
  import PhotoDupCleanerCore
  import Testing

  // Reviewing the Photo Groups of the Library Model (spec 0002, Suggestion
  // and Decisions): Done, Keep All, the Photo Groups to review and those
  // reviewed, and the next to review.

  /// The second Photo of the copies-far-apart Fixture, the copied one, which
  /// ranks first and is its Photo Group's Suggestion's Keeper.
  private let copied = "copies-far-apart-2"
  /// Its copy saved again three months later.
  private let firstCopy = "copies-far-apart-copy-1"
  /// When each Photo of its Photo Group was last modified, as a reviewed
  /// Decision holds them once the User reviewed it.
  private let copiesFarApartAsReviewed = Dictionary(
    uniqueKeysWithValues: Fixture.copiesFarApart.photos.map(\.photo)
      .filter { copiesFarApart.contains($0.id) }.map { ($0.id, $0.modificationDate) })

  /// A model after a Scan of the copies-far-apart Fixture, on the store
  /// given or a new one in memory, and its one Photo Group, whose Suggestion
  /// keeps the copied Photo alone.
  @MainActor
  private func copiesScanned(store: (any LibraryModelStore)? = nil) async throws -> (
    model: LibraryModel, photoGroup: PhotoGroup
  ) {
    let model = try model(of: Fixture.copiesFarApart.photos, store: store)
    await model.scan()
    let photoGroup = try #require(model.photoGroups.first)
    try #require(photoGroup.id == copiesFarApart)
    try #require(photoGroup.suggestion.keepers == [copied])
    return (model, photoGroup)
  }

  @MainActor @Test func doneStoresTheSuggestionsKeepersAsAReviewedDecisionWhereTheUserChangedNone()
    async throws
  {
    let store = try SwiftDataStore()
    let (model, photoGroup) = try await copiesScanned(store: store)

    await model.confirm(photoGroup.id)

    let reviewed = Decision(
      photoIDs: Set(copiesFarApart), keepers: [copied], isReviewed: true,
      modificationDatesAsReviewed: copiesFarApartAsReviewed)
    let confirmed = try #require(model.photoGroups.first)
    #expect(confirmed.decision == reviewed)
    #expect(confirmed.isReviewed)
    #expect(confirmed.keepers == [copied])
    #expect(try await store.decisions() == [reviewed])
  }

  @MainActor @Test func doneStoresTheKeepersTheUserChoseAsAReviewedDecision() async throws {
    let store = try SwiftDataStore()
    let (model, photoGroup) = try await copiesScanned(store: store)
    await model.toggleKeeper(firstCopy, in: photoGroup.id)

    await model.confirm(photoGroup.id)

    let reviewed = Decision(
      photoIDs: Set(copiesFarApart), keepers: [copied, firstCopy], isReviewed: true,
      modificationDatesAsReviewed: copiesFarApartAsReviewed)
    #expect(model.photoGroups.first?.decision == reviewed)
    #expect(model.photoGroups.first?.keepers == [copied, firstCopy])
    #expect(try await store.decisions() == [reviewed])
  }

  @MainActor @Test func keepAllStoresAReviewedDecisionWhoseKeepersAreAllItsPhotos() async throws {
    let store = try SwiftDataStore()
    let (model, photoGroup) = try await copiesScanned(store: store)

    await model.keepAll(photoGroup.id)

    let reviewed = Decision(
      photoIDs: Set(copiesFarApart), keepers: Set(copiesFarApart), isReviewed: true,
      modificationDatesAsReviewed: copiesFarApartAsReviewed)
    let kept = try #require(model.photoGroups.first)
    #expect(kept.decision == reviewed)
    #expect(kept.isReviewed)
    #expect(kept.keepers == Set(copiesFarApart))
    #expect(try await store.decisions() == [reviewed])
  }

  @MainActor @Test func doneOrKeepAllOnAPhotoGroupTheModelDoesNotHoldChangesNothing() async throws {
    let store = try SwiftDataStore()
    let (model, photoGroup) = try await copiesScanned(store: store)

    await model.confirm([copied, firstCopy])
    await model.keepAll(["copies-far-apart-1", copied])

    #expect(model.photoGroups == [photoGroup])
    #expect(try await store.decisions() == [])
    // So the app gives no success haptic.
    #expect(model.reviewsMade == 0)
  }

  @MainActor @Test func aReviewTheStoreCannotSaveAppliesAllTheSame() async throws {
    let (model, photoGroup) = try await copiesScanned(store: FailingStore())

    await model.keepAll(photoGroup.id)

    #expect(model.reviewedPhotoGroups.map(\.keepers) == [Set(copiesFarApart)])
    #expect(model.reviewsMade == 1)
  }

  // The success haptic that follows each review (spec 0006, Reviewing) is
  // driven by the reviews the model makes, which it counts.

  @MainActor @Test func doneAndKeepAllEachMakeAReviewThatTheModelCounts() async throws {
    let (model, photoGroup) = try await copiesScanned()
    #expect(model.reviewsMade == 0)

    await model.confirm(photoGroup.id)

    #expect(model.reviewsMade == 1)
    // A reviewed Photo Group, opened from the Reviewed tab, is reviewed again.
    await model.keepAll(photoGroup.id)
    #expect(model.reviewsMade == 2)
    await model.confirm(photoGroup.id)
    #expect(model.reviewsMade == 3)
  }

  /// A toggle of Keep makes a Decision that is not reviewed; a Scan and a
  /// library check, and a launch on a store whose Photo Groups are all
  /// reviewed, review nothing.
  @MainActor @Test func aToggleAScanALibraryCheckAndALaunchMakeNoReview() async throws {
    let (scanned, photoGroup) = try await copiesScanned()
    try #require(await scanned.toggleKeeper(firstCopy, in: photoGroup.id) == nil)
    await scanned.scan()
    await scanned.open()
    #expect(scanned.reviewsMade == 0)

    let launched = try model(
      of: Fixture.series.photos, store: try await storeOfTheSeriesReviewed())
    await launched.open()

    #expect(launched.showsAllPhotoGroupsReviewed)
    #expect(launched.reviewsMade == 0)
  }

  /// As where the User reviews the Photo Groups shown at launch while the
  /// app checks the library (spec 0002, user story 19).
  @MainActor @Test(.waitLimit) func whileTheModelChecksTheLibraryAStoredPhotoGroupCanBeReviewed()
    async throws
  {
    let photos = Fixture.copiesFarApart.photos
    let library = HeldLibrary(InMemoryPhotoLibrary(photos))
    let launched = LibraryModel(
      library: library, analyzer: StandInAnalyzer(), store: try await storeScanned(photos))
    let opening = Task { await launched.open() }
    try #require(await eventually { library.isHolding })
    try #require(launched.photoGroups.map(\.id) == [copiesFarApart])

    await launched.confirm(copiesFarApart)

    #expect(launched.libraryCheck == .checking)
    #expect(launched.showsAllPhotoGroupsReviewed)
    library.letGo()
    await opening.value
    #expect(launched.reviewedPhotoGroups.map(\.id) == [copiesFarApart])
  }

  @MainActor @Test func togglingKeepInAReviewedPhotoGroupMakesItToReviewAgain() async throws {
    let store = try SwiftDataStore()
    let (model, photoGroup) = try await copiesScanned(store: store)
    await model.confirm(photoGroup.id)

    #expect(await model.toggleKeeper(firstCopy, in: photoGroup.id) == nil)

    let unreviewed = Decision(photoIDs: Set(copiesFarApart), keepers: [copied, firstCopy])
    let changed = try #require(model.photoGroups.first)
    #expect(changed.decision == unreviewed)
    #expect(!changed.isReviewed)
    #expect(model.photoGroupsToReview.map(\.id) == [copiesFarApart])
    #expect(model.reviewedPhotoGroups.isEmpty)
    #expect(try await store.decisions() == [unreviewed])
  }

  @MainActor @Test func aPhotoGroupChangedSinceItsReviewIsReviewedAgainWithTheNextDone()
    async throws
  {
    let store = try SwiftDataStore()
    let (model, photoGroup) = try await copiesScanned(store: store)
    await model.keepAll(photoGroup.id)
    await model.toggleKeeper(firstCopy, in: photoGroup.id)

    await model.confirm(photoGroup.id)

    let reviewed = Decision(
      photoIDs: Set(copiesFarApart), keepers: [copied, "copies-far-apart-copy-2"],
      isReviewed: true,
      modificationDatesAsReviewed: copiesFarApartAsReviewed)
    #expect(model.photoGroups.first?.decision == reviewed)
    #expect(model.reviewedPhotoGroups.map(\.id) == [copiesFarApart])
    #expect(try await store.decisions() == [reviewed])
  }

  @MainActor @Test func aToggleWhoseMarkStaysLeavesAReviewedPhotoGroupReviewed() async throws {
    let store = try SwiftDataStore()
    let (model, photoGroup) = try await copiesScanned(store: store)
    await model.confirm(photoGroup.id)

    #expect(await model.toggleKeeper(copied, in: photoGroup.id) == .lastKeeper)

    let reviewed = Decision(
      photoIDs: Set(copiesFarApart), keepers: [copied], isReviewed: true,
      modificationDatesAsReviewed: copiesFarApartAsReviewed)
    #expect(model.photoGroups.first?.decision == reviewed)
    #expect(try await store.decisions() == [reviewed])
  }

  @MainActor @Test func aReviewedPhotoGroupThatGainedACopyIsToReviewAgainWithItsSuggestion()
    async throws
  {
    let store = try SwiftDataStore()
    let (model, library) = try modelAndLibrary(of: Fixture.copiesFarApart.photos, store: store)
    await model.scan()
    await model.keepAll(copiesFarApart)
    let reviewed = try #require(model.photoGroups.first?.decision)

    library.change(to: Fixture.copiesFarApartWithAnotherCopy.photos)
    await model.scan()

    let changed = try #require(model.photoGroups.first)
    #expect(Set(changed.id) == Set(copiesFarApart + ["copies-far-apart-copy-3"]))
    #expect(!changed.isReviewed)
    #expect(changed.decision == nil)
    #expect(changed.hasChangedSinceItsDecision)
    #expect(changed.keepers == changed.suggestion.keepers)
    #expect(model.photoGroupsToReview.map(\.id) == [changed.id])
    #expect(model.reviewedPhotoGroups.isEmpty)
    // It waits, as every Decision does, until the same Photos are together
    // again.
    #expect(try await store.decisions() == [reviewed])
  }

  /// The series Fixture less its second shot, as where the User deleted it
  /// in Photos while the app was away: the library check drops it from the
  /// Photo Group of the series, which keeps its other three shots.
  @MainActor @Test func aReviewedPhotoGroupThatLostAPhotoIsToReviewAgainWithItsSuggestion()
    async throws
  {
    let photos = Fixture.series.photos
    let (model, library) = try modelAndLibrary(of: photos)
    await model.scan()
    await model.keepAll(seriesPhotoGroups[1])
    await model.confirm(seriesPhotoGroups[0])

    library.change(to: photos.filter { $0.photo.id != "series-shot-2" })
    await model.open()

    let shots = ["series-shot-4", "series-shot-3", "series-shot-1"]
    #expect(model.photoGroups.map(\.id) == [seriesPhotoGroups[0], shots])
    let changed = try #require(model.photoGroups.last)
    #expect(!changed.isReviewed)
    #expect(changed.keepers == changed.suggestion.keepers)
    #expect(model.photoGroupsToReview.map(\.id) == [shots])
    #expect(model.reviewedPhotoGroups.map(\.id) == [seriesPhotoGroups[0]])
  }

  @MainActor @Test func aReviewedPhotoGroupIsReviewedAgainOnceItHoldsItsPhotosAgain() async throws {
    let (model, library) = try modelAndLibrary(of: Fixture.copiesFarApart.photos)
    await model.scan()
    await model.confirm(copiesFarApart)
    library.change(to: Fixture.copiesFarApartWithAnotherCopy.photos)
    await model.scan()

    library.change(to: Fixture.copiesFarApart.photos)
    await model.scan()

    #expect(model.reviewedPhotoGroups.map(\.id) == [copiesFarApart])
  }

  /// A store in memory that holds what a complete Scan of the series Fixture
  /// left in it, with its first Photo Group confirmed with Done and its
  /// second kept whole with Keep All, as the model saves them for the next
  /// launch.
  @MainActor
  private func storeOfTheSeriesReviewed() async throws -> SwiftDataStore {
    let store = try SwiftDataStore()
    let model = try model(of: Fixture.series.photos, store: store)
    await model.scan()
    await model.confirm(seriesPhotoGroups[0])
    await model.keepAll(seriesPhotoGroups[1])
    await model.waitUntilTheStoreKeepsWhatItShows()
    return store
  }

  @MainActor @Test func theStoreKeepsThePhotoGroupsForTheLaunchWithTheirReviews() async throws {
    let store = try SwiftDataStore()
    let model = try model(of: Fixture.series.photos, store: store)
    await model.scan()
    await model.confirm(seriesPhotoGroups[0])
    let series = try #require(model.photoGroups.last)
    let unmarked = try #require(series.photos.first { !series.keeps($0.id) })
    try #require(await model.toggleKeeper(unmarked.id, in: series.id) == nil)

    await model.waitUntilTheStoreKeepsWhatItShows()

    let stored = try await store.photoGroups()
    #expect(stored.map(\.isReviewed) == [true, false])
    #expect(stored == model.photoGroups)
  }

  @MainActor @Test func reviewsAreKeptAcrossTheScansOfTheModel() async throws {
    let model = try model(of: Fixture.series.photos)
    await model.scan()
    await model.confirm(seriesPhotoGroups[0])

    await model.scan()

    #expect(model.reviewedPhotoGroups.map(\.id) == [seriesPhotoGroups[0]])
    #expect(model.photoGroupsToReview.map(\.id) == [seriesPhotoGroups[1]])
  }

  @MainActor @Test func reviewsAreKeptAcrossTheLibraryChecksOfTheModel() async throws {
    let model = try model(of: Fixture.series.photos)
    await model.scan()
    await model.confirm(seriesPhotoGroups[0])

    await model.open()

    #expect(model.reviewedPhotoGroups.map(\.id) == [seriesPhotoGroups[0]])
    #expect(model.photoGroupsToReview.map(\.id) == [seriesPhotoGroups[1]])
  }

  @MainActor @Test func reviewsAreKeptAcrossLaunches() async throws {
    let launched = try model(
      of: Fixture.series.photos, store: try await storeOfTheSeriesReviewed())

    await launched.open()

    #expect(launched.reviewedPhotoGroups.map(\.id) == seriesPhotoGroups)
    #expect(launched.showsAllPhotoGroupsReviewed)
    #expect(launched.photoGroups.last?.keepers == Set(seriesPhotoGroups[1]))
  }

  @MainActor @Test func reviewsAreKeptAcrossLaunchesAndTheScanAfter() async throws {
    let launched = try model(
      of: Fixture.series.photos, store: try await storeOfTheSeriesReviewed())

    await launched.scan()

    #expect(launched.reviewedPhotoGroups.map(\.id) == seriesPhotoGroups)
  }

  @MainActor @Test(.waitLimit)
  func atLaunchTheStoredPhotoGroupsHoldTheirReviewsBeforeTheLibraryIsRead()
    async throws
  {
    let library = HeldLibrary(InMemoryPhotoLibrary(Fixture.series.photos))
    let launched = LibraryModel(
      library: library, analyzer: StandInAnalyzer(), store: try await storeOfTheSeriesReviewed())

    let opening = Task { await launched.open() }

    #expect(await eventually { launched.photoGroups.map(\.id) == seriesPhotoGroups })
    #expect(launched.libraryCheck == .checking)
    #expect(launched.reviewedPhotoGroups.map(\.id) == seriesPhotoGroups)
    #expect(launched.showsAllPhotoGroupsReviewed)
    library.letGo()
    await opening.value
  }

  /// A store as the app wrote it once spec 0001 was complete, before
  /// reviewing, opened as the app opens it: with the Analyses that a Scan of
  /// the copies-far-apart Fixture makes, and a Decision on the Photos given,
  /// which keeps its first copy beside the copied Photo.
  @MainActor
  private func storeOfSpec0001(decidingOn photoIDs: Set<Photo.ID>) async throws -> SwiftDataStore {
    let analyses = try await storeScanned(Fixture.copiesFarApart.photos).analyses()
    let directory = temporaryDirectory()
    try StoreOfSpec0001.write(
      to: directory, analyses: analyses.map(StoreOfSpec0001.StoredAnalysis.init),
      decisions: [try .init(photos: photoIDs, keepers: [copied, firstCopy])],
      settings: .init(
        key: "settings", duplicateThreshold: 0.15, similarThreshold: 0.5, timeWindow: 300,
        groupsScreenshots: false, faceQualityWeight: 0.35, sharpnessWeight: 0.25,
        aestheticsWeight: 0.25, pixelCountWeight: 0.15, prefersEditedPhotos: true))
    return try SwiftDataStore(directory: directory)
  }

  @MainActor @Test func aDecisionOfSpec0001AppliesUnreviewedWhereAPhotoGroupHoldsExactlyItsPhotos()
    async throws
  {
    let launched = try model(
      of: Fixture.copiesFarApart.photos,
      store: try await storeOfSpec0001(decidingOn: Set(copiesFarApart)))

    await launched.open()

    let decided = try #require(launched.photoGroups.first)
    #expect(decided.id == copiesFarApart)
    #expect(
      decided.decision
        == Decision(photoIDs: Set(copiesFarApart), keepers: [copied, firstCopy], isReviewed: false))
    #expect(decided.keepers == [copied, firstCopy])
    #expect(launched.photoGroupsToReview.map(\.id) == [copiesFarApart])
    #expect(launched.reviewedPhotoGroups.isEmpty)
  }

  @MainActor @Test func aDecisionOfSpec0001AppliesToNoPhotoGroupThatHoldsOtherPhotos() async throws
  {
    let launched = try model(
      of: Fixture.copiesFarApart.photos,
      store: try await storeOfSpec0001(decidingOn: [copied, firstCopy]))

    await launched.open()

    let changed = try #require(launched.photoGroups.first)
    #expect(changed.id == copiesFarApart)
    #expect(changed.decision == nil)
    #expect(changed.hasChangedSinceItsDecision)
    #expect(changed.keepers == [copied])
    #expect(launched.photoGroupsToReview.map(\.id) == [copiesFarApart])
  }

  @MainActor @Test func aDecisionOfSpec0001IsReviewedWithDone() async throws {
    let store = try await storeOfSpec0001(decidingOn: Set(copiesFarApart))
    let launched = try model(of: Fixture.copiesFarApart.photos, store: store)
    await launched.open()

    await launched.confirm(copiesFarApart)

    let reviewed = Decision(
      photoIDs: Set(copiesFarApart), keepers: [copied, firstCopy], isReviewed: true,
      modificationDatesAsReviewed: copiesFarApartAsReviewed)
    #expect(launched.reviewedPhotoGroups.map(\.decision) == [reviewed])
    #expect(try await store.decisions() == [reviewed])
  }

  @MainActor @Test func withoutAReviewEveryPhotoGroupIsToReviewAndNoneIsReviewed() async throws {
    let model = try model(of: Fixture.series.photos)

    await model.scan()

    #expect(model.photoGroupsToReview.map(\.id) == seriesPhotoGroups)
    #expect(model.reviewedPhotoGroups.isEmpty)
    #expect(!model.showsAllPhotoGroupsReviewed)
  }

  @MainActor @Test func aPhotoGroupConfirmedLeavesThoseToReviewForThoseReviewed() async throws {
    let model = try model(of: Fixture.series.photos)
    await model.scan()

    await model.confirm(seriesPhotoGroups[0])

    #expect(model.photoGroupsToReview.map(\.id) == [seriesPhotoGroups[1]])
    #expect(model.reviewedPhotoGroups.map(\.id) == [seriesPhotoGroups[0]])
    #expect(!model.showsAllPhotoGroupsReviewed)
  }

  @MainActor @Test func thePhotoGroupsReviewedAreNewestFirstWhateverTheOrderOfTheirReviews()
    async throws
  {
    let model = try model(of: Fixture.series.photos)
    await model.scan()

    await model.keepAll(seriesPhotoGroups[1])
    await model.confirm(seriesPhotoGroups[0])

    #expect(model.reviewedPhotoGroups.map(\.id) == seriesPhotoGroups)
  }

  @MainActor @Test func onceNoPhotoGroupIsLeftToReviewTheScreenSaysAllGroupsReviewed() async throws
  {
    let model = try model(of: Fixture.series.photos)
    await model.scan()

    await model.confirm(seriesPhotoGroups[0])
    await model.keepAll(seriesPhotoGroups[1])

    #expect(model.photoGroupsToReview.isEmpty)
    #expect(model.reviewedPhotoGroups.map(\.id) == seriesPhotoGroups)
    #expect(model.showsAllPhotoGroupsReviewed)
  }

  /// Where there is none, the screen says "No similar photos found" instead.
  @MainActor @Test func withoutAPhotoGroupNoneIsToReviewOrReviewedAndTheScreenSaysNotAllReviewed()
    async throws
  {
    let model = try model(of: Fixture.small.photos)

    await model.scan()

    #expect(model.photoGroups.isEmpty)
    #expect(model.photoGroupsToReview.isEmpty)
    #expect(model.reviewedPhotoGroups.isEmpty)
    #expect(!model.showsAllPhotoGroupsReviewed)
    #expect(model.showsNoSimilarPhotosFound)
  }

  /// A model after a Scan of the favorites-and-edited Fixture, and the
  /// identifiers of its three Photo Groups, newest first.
  @MainActor
  private func favoritesScanned() async throws -> (
    model: LibraryModel, photoGroups: [PhotoGroup.ID]
  ) {
    let model = try model(of: Fixture.favoritesAndEdited.photos)
    await model.scan()
    try #require(model.photoGroups.count == 3)
    return (model, model.photoGroups.map(\.id))
  }

  @MainActor @Test func theNextPhotoGroupToReviewAfterTheFirstIsTheSecond() async throws {
    let (model, photoGroups) = try await favoritesScanned()

    await model.confirm(photoGroups[0])

    #expect(model.nextPhotoGroupToReview(after: photoGroups[0])?.id == photoGroups[1])
  }

  @MainActor @Test func theNextPhotoGroupToReviewAfterAMiddleOneIsTheLast() async throws {
    let (model, photoGroups) = try await favoritesScanned()

    await model.confirm(photoGroups[1])

    #expect(model.nextPhotoGroupToReview(after: photoGroups[1])?.id == photoGroups[2])
  }

  @MainActor @Test func theNextPhotoGroupToReviewAfterTheLastIsTheFirstLeftToReview() async throws {
    let (model, photoGroups) = try await favoritesScanned()

    await model.keepAll(photoGroups[2])

    #expect(model.nextPhotoGroupToReview(after: photoGroups[2])?.id == photoGroups[0])
  }

  @MainActor @Test func theNextPhotoGroupToReviewPassesOverThoseReviewed() async throws {
    let (model, photoGroups) = try await favoritesScanned()
    await model.confirm(photoGroups[1])

    await model.confirm(photoGroups[0])

    #expect(model.nextPhotoGroupToReview(after: photoGroups[0])?.id == photoGroups[2])
  }

  @MainActor @Test func theNextPhotoGroupToReviewAfterTheLastPassesOverTheFirstReviewed()
    async throws
  {
    let (model, photoGroups) = try await favoritesScanned()
    await model.confirm(photoGroups[0])

    await model.confirm(photoGroups[2])

    #expect(model.nextPhotoGroupToReview(after: photoGroups[2])?.id == photoGroups[1])
  }

  @MainActor @Test func afterTheLastPhotoGroupToReviewNoneIsNext() async throws {
    let (model, photoGroups) = try await favoritesScanned()
    await model.confirm(photoGroups[0])
    await model.keepAll(photoGroups[2])

    await model.confirm(photoGroups[1])

    #expect(model.nextPhotoGroupToReview(after: photoGroups[1]) == nil)
  }

  /// As before its Done, where the User asks for the next one.
  @MainActor @Test func aPhotoGroupLeftToReviewIsNotItsOwnNext() async throws {
    let (model, photoGroups) = try await favoritesScanned()
    await model.confirm(photoGroups[0])
    await model.confirm(photoGroups[1])

    #expect(model.nextPhotoGroupToReview(after: photoGroups[2]) == nil)
  }

  /// As where a Scan took Photos from it, or added some, since.
  @MainActor @Test func afterAPhotoGroupTheModelDoesNotHoldTheNextIsTheFirstLeftToReview()
    async throws
  {
    let (model, photoGroups) = try await favoritesScanned()
    await model.confirm(photoGroups[0])

    #expect(
      model.nextPhotoGroupToReview(after: ["favorites-and-edited-1"])?.id == photoGroups[1])
  }

  @MainActor @Test func withoutAPhotoGroupNoneIsNextToReview() async throws {
    let model = try model(of: Fixture.small.photos)
    await model.scan()

    #expect(model.nextPhotoGroupToReview(after: ["small-1", "small-2"]) == nil)
  }

  // The Celebration of the last review (spec 0006, The Celebrations): the
  // review that leaves no Photo Group to review starts it, and its burst is
  // due until the Similar Photos tab plays it, the User goes to the other
  // tab, or a Photo Group to review comes back; nothing else starts it. A
  // swipe on a row of the Similar Photos tab reviews as Done and Keep All on
  // the Photo Group's screen do, with `confirm(_:)` and `keepAll(_:)`, so
  // what holds for them holds for a review by swipe.

  /// A model after a Scan of the series Fixture, with the Photo Group of
  /// its four shots kept whole with Keep All, so that the Photo Group of its
  /// first Photo and its copy is the last to review; and its library, which
  /// a test changes.
  @MainActor
  private func seriesWithTheShotsReviewed() async throws -> (
    model: LibraryModel, library: InMemoryPhotoLibrary
  ) {
    let (model, library) = try modelAndLibrary(of: Fixture.series.photos)
    await model.scan()
    await model.keepAll(seriesPhotoGroups[1])
    try #require(model.photoGroupsToReview.map(\.id) == [seriesPhotoGroups[0]])
    return (model, library)
  }

  @MainActor @Test func doneOnTheLastPhotoGroupToReviewStartsTheCelebration() async throws {
    let (model, _) = try await seriesWithTheShotsReviewed()

    await model.confirm(seriesPhotoGroups[0])

    #expect(model.showsAllPhotoGroupsReviewed)
    #expect(model.burstOfTheLastReviewIsDue)
  }

  @MainActor @Test func keepAllOnTheLastPhotoGroupToReviewStartsTheCelebration() async throws {
    let (model, _) = try await seriesWithTheShotsReviewed()

    await model.keepAll(seriesPhotoGroups[0])

    #expect(model.showsAllPhotoGroupsReviewed)
    #expect(model.burstOfTheLastReviewIsDue)
  }

  @MainActor @Test func aReviewThatLeavesOneToReviewStartsNoCelebration() async throws {
    let model = try model(of: Fixture.series.photos)
    await model.scan()

    await model.confirm(seriesPhotoGroups[0])

    #expect(model.photoGroupsToReview.map(\.id) == [seriesPhotoGroups[1]])
    #expect(!model.burstOfTheLastReviewIsDue)
  }

  /// The burst plays once: the Similar Photos tab plays it as "All groups
  /// reviewed" shows, which stays.
  @MainActor @Test func theBurstThatPlayedIsNoLongerDue() async throws {
    let (model, _) = try await seriesWithTheShotsReviewed()
    await model.confirm(seriesPhotoGroups[0])
    try #require(model.burstOfTheLastReviewIsDue)

    model.markTheBurstOfTheLastReviewPlayed()

    #expect(model.showsAllPhotoGroupsReviewed)
    #expect(!model.burstOfTheLastReviewIsDue)
  }

  /// As where the User reviewed the last Photo Group to review on a Photo
  /// Group screen opened from the Reviewed tab, and then goes to the Similar
  /// Photos tab: that is a later visit, where the burst shows still.
  @MainActor @Test func aChangeOfTabBeforeTheBurstPlaysEndsIt() async throws {
    let (model, _) = try await seriesWithTheShotsReviewed()
    await model.confirm(seriesPhotoGroups[0])
    try #require(model.burstOfTheLastReviewIsDue)

    model.leaveTheTab()

    #expect(model.showsAllPhotoGroupsReviewed)
    #expect(!model.burstOfTheLastReviewIsDue)
  }

  /// A toggle of Keep makes the one Photo Group of the copies-far-apart
  /// Fixture one to review again before the burst plays: the chore is not
  /// done any more.
  @MainActor @Test func aPhotoGroupToReviewThatComesBackBeforeTheBurstPlaysEndsIt() async throws {
    let (model, photoGroup) = try await copiesScanned()
    await model.confirm(photoGroup.id)
    try #require(model.burstOfTheLastReviewIsDue)

    try #require(await model.toggleKeeper(firstCopy, in: photoGroup.id) == nil)

    #expect(model.photoGroupsToReview.map(\.id) == [copiesFarApart])
    #expect(!model.burstOfTheLastReviewIsDue)
  }

  /// As where the User opens a reviewed Photo Group from the Reviewed tab
  /// and reviews it again: none was left to review before it.
  @MainActor @Test func aReviewOfAPhotoGroupReviewedAlreadyStartsNoCelebration() async throws {
    let (model, _) = try await seriesWithTheShotsReviewed()
    await model.confirm(seriesPhotoGroups[0])
    model.markTheBurstOfTheLastReviewPlayed()

    await model.keepAll(seriesPhotoGroups[1])
    await model.confirm(seriesPhotoGroups[0])

    #expect(model.showsAllPhotoGroupsReviewed)
    #expect(!model.burstOfTheLastReviewIsDue)
  }

  /// A toggle of Keep makes the one Photo Group of the copies-far-apart
  /// Fixture one to review again, and Done reviews the last again.
  @MainActor @Test func eachReviewThatLeavesNoneToReviewStartsTheCelebrationAgain() async throws {
    let (model, photoGroup) = try await copiesScanned()
    await model.confirm(photoGroup.id)
    model.markTheBurstOfTheLastReviewPlayed()
    try #require(await model.toggleKeeper(firstCopy, in: photoGroup.id) == nil)
    try #require(model.photoGroupsToReview.map(\.id) == [copiesFarApart])

    await model.confirm(photoGroup.id)

    #expect(model.showsAllPhotoGroupsReviewed)
    #expect(model.burstOfTheLastReviewIsDue)
  }

  @MainActor @Test func doneOrKeepAllWithoutAPhotoGroupStartsNoCelebration() async throws {
    let model = try model(of: Fixture.small.photos)
    await model.scan()

    await model.confirm(["small-1", "small-2"])
    await model.keepAll(["small-1", "small-2"])

    #expect(!model.showsAllPhotoGroupsReviewed)
    #expect(!model.burstOfTheLastReviewIsDue)
  }

  @MainActor @Test func aLaunchOnAStoreWhosePhotoGroupsAreAllReviewedStartsNoCelebration()
    async throws
  {
    let launched = try model(
      of: Fixture.series.photos, store: try await storeOfTheSeriesReviewed())

    await launched.open()

    #expect(launched.showsAllPhotoGroupsReviewed)
    #expect(!launched.burstOfTheLastReviewIsDue)
  }

  /// The User deleted the copy of the series' first Photo in Photos while
  /// the app was away: the library check drops the Photo Group of the first
  /// Photo and its copy, the last to review, and the Check follows, as the
  /// last Scan was complete.
  @MainActor @Test func anOpeningWhoseLibraryCheckAndCheckLeaveNoneToReviewStartsNoCelebration()
    async throws
  {
    let (model, library) = try await seriesWithTheShotsReviewed()
    library.change(to: Fixture.seriesLessTheCopy.photos)
    model.leaveTheForeground()

    await model.open()

    #expect(model.reviewedPhotoGroups.map(\.id) == [seriesPhotoGroups[1]])
    #expect(model.showsAllPhotoGroupsReviewed)
    #expect(!model.burstOfTheLastReviewIsDue)
  }

  @MainActor @Test func aScanThatLeavesNoneToReviewStartsNoCelebration() async throws {
    let (model, library) = try await seriesWithTheShotsReviewed()
    library.change(to: Fixture.seriesLessTheCopy.photos)

    await model.scan()

    #expect(model.reviewedPhotoGroups.map(\.id) == [seriesPhotoGroups[1]])
    #expect(model.showsAllPhotoGroupsReviewed)
    #expect(!model.burstOfTheLastReviewIsDue)
  }
#endif
