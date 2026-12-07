// The Library Model under test runs on the Stand-ins, which exist in debug
// builds only.
#if DEBUG
  import Foundation
  import PhotoDupCleanerCore
  import Testing

  // Deleting the Photos of the reviewed Photo Groups that are not their
  // Keepers (spec 0002, Deletion), on the reviewed Fixtures: of the three
  // Photo Groups of the favorites-and-edited Fixture's Photos, newest first,
  // the User reviewed the first, keeping its favorite copy, and the last,
  // keeping its edited shot.

  /// The newest Photo Group: the second Photo, its edited copy and its
  /// favorite copy, which the User reviewed, keeping the favorite copy.
  private let secondAndItsCopies = favoritesAndEditedPhotoGroups[0]
  /// The next: the first Photo and its two favorite copies, to review.
  private let firstAndItsCopies = favoritesAndEditedPhotoGroups[1]
  /// The oldest: the series of three shots, which the User reviewed, keeping
  /// the edited shot.
  private let shots = favoritesAndEditedPhotoGroups[2]
  /// What a Deletion deletes of the reviewed Fixture: the second Photo and
  /// its edited copy, and the first two shots.
  private let deletedOfTheSecond = ["favorites-and-edited-edited", "favorites-and-edited-2"]
  private let deletedOfTheShots = ["favorites-and-edited-shot-2", "favorites-and-edited-shot-1"]

  /// A model after a Scan of the Fixture's Photos, on a store in memory that
  /// held the Fixture's Decisions before it, as the app launches on the
  /// Fixture with an empty store, with its in-memory library, which answers
  /// a request to delete as `deleting` says, and changes right before
  /// deleting as the Fixture does.
  @MainActor
  private func scanned(
    _ fixture: Fixture = .reviewed,
    deleting: InMemoryPhotoLibrary.Deleting = .answeredAtOnce(allowing: true)
  ) async throws -> (model: LibraryModel, library: InMemoryPhotoLibrary, store: SwiftDataStore) {
    let library = InMemoryPhotoLibrary(fixture: fixture, deleting: deleting)
    let store = try SwiftDataStore(holding: fixture.decisions)
    let model = LibraryModel(library: library, analyzer: StandInAnalyzer(), store: store)
    await model.scan()
    try #require(model.photoGroups.map(\.id) == favoritesAndEditedPhotoGroups)
    return (model, library, store)
  }

  // What a Deletion deletes.

  @MainActor @Test
  func theDeletionCoversEveryPhotoOfTheReviewedPhotoGroupsThatIsNotAKeeperAndNoOther()
    async throws
  {
    let (model, _, _) = try await scanned()

    #expect(model.reviewedPhotoGroups.map(\.id) == [secondAndItsCopies, shots])
    #expect(model.photosToDelete.map(\.id) == deletedOfTheSecond + deletedOfTheShots)
    #expect(model.photosStaying == 2)
    #expect(model.canDelete)
  }

  @MainActor @Test func withoutAReviewedPhotoGroupTheDeletionCoversNoPhotoAndAsksNothing()
    async throws
  {
    let library = InMemoryPhotoLibrary(Fixture.reviewed.photos)
    let model = LibraryModel(
      library: library, analyzer: StandInAnalyzer(), store: try SwiftDataStore())
    await model.scan()
    try #require(model.photoGroups.count == 3)

    #expect(model.photosToDelete.isEmpty)
    #expect(model.photosStaying == 0)
    #expect(!model.canDelete)
    #expect(await model.delete() == nil)
    #expect(library.deletionRequests.isEmpty)
  }

  @MainActor @Test func aPhotoGroupKeptWholeAddsNoPhotoToTheDeletionAndAllItsPhotosStay()
    async throws
  {
    let (model, _, _) = try await scanned()

    await model.keepAll(firstAndItsCopies)

    #expect(model.photosToDelete.map(\.id) == deletedOfTheSecond + deletedOfTheShots)
    #expect(model.photosStaying == 5)
  }

  /// A Decision that leaves out a favorite, as one stored before the Photo
  /// became one: the Photo Group keeps every favorite all the same.
  @MainActor @Test func aFavoriteIsNeverAmongThePhotosToDeleteThoughTheDecisionDoesNotKeepIt()
    async throws
  {
    let fixture = Fixture.reviewed
    let library = InMemoryPhotoLibrary(fixture.photos)
    let store = try SwiftDataStore(holding: [
      Decision(
        photoIDs: Set(firstAndItsCopies), keepers: ["favorites-and-edited-1"], isReviewed: true)
    ])
    let model = LibraryModel(library: library, analyzer: StandInAnalyzer(), store: store)
    await model.scan()

    #expect(model.reviewedPhotoGroups.map(\.id) == [firstAndItsCopies])
    #expect(model.photosToDelete.isEmpty)
    #expect(!model.canDelete)
  }

  /// A Decision that keeps none of its Photos, which neither Done nor Keep
  /// All makes: the Photo Group keeps at least one Photo all the same.
  @MainActor @Test func aReviewedPhotoGroupThatWouldKeepNoPhotoAddsNoneToTheDeletion() async throws
  {
    let library = InMemoryPhotoLibrary(Fixture.reviewed.photos)
    let store = try SwiftDataStore(holding: [
      Decision(photoIDs: Set(shots), keepers: [], isReviewed: true)
    ])
    let model = LibraryModel(library: library, analyzer: StandInAnalyzer(), store: store)
    await model.scan()

    #expect(model.reviewedPhotoGroups.map(\.id) == [shots])
    #expect(model.photosToDelete.isEmpty)
    #expect(model.photosStaying == 3)
    #expect(await model.delete() == nil)
    #expect(library.deletionRequests.isEmpty)
  }

  // When it waits.

  @MainActor @Test(.waitLimit) func theDeletionWaitsWhileTheModelChecksTheLibrary() async throws {
    let (scannedModel, inMemory, store) = try await scanned()
    await scannedModel.waitUntilTheStoreKeepsWhatItShows()
    let library = HeldLibrary(inMemory)
    let launched = LibraryModel(library: library, analyzer: StandInAnalyzer(), store: store)
    let opening = Task { await launched.open() }
    try #require(await eventually { library.isHolding })
    try #require(launched.photoGroups.map(\.id) == favoritesAndEditedPhotoGroups)

    #expect(launched.photosToDelete.count == 4)
    #expect(launched.deletionWaitsFor == .libraryCheck)
    #expect(!launched.canDelete)
    #expect(await launched.delete() == nil)
    #expect(inMemory.deletionRequests.isEmpty)

    library.letGo()
    await opening.value
    #expect(launched.deletionWaitsFor == nil)
    #expect(launched.canDelete)
  }

  /// A Scan the User starts while the library check at launch reads the
  /// library: the Deletion waits for the Scan, whose status the screen shows
  /// in place of "Checking for changes…".
  @MainActor @Test(.waitLimit)
  func whileAScanRunsAndTheModelChecksTheLibraryTheDeletionWaitsForTheScan() async throws {
    let (scannedModel, inMemory, store) = try await scanned()
    await scannedModel.waitUntilTheStoreKeepsWhatItShows()
    let library = HeldLibrary(inMemory)
    let launched = LibraryModel(library: library, analyzer: StandInAnalyzer(), store: store)
    let opening = Task { await launched.open() }
    try #require(await eventually { library.isHolding })
    let scan = Task { await launched.scan() }
    try #require(await eventually { launched.scanState == .running })
    try #require(launched.libraryCheck == .checking)

    #expect(launched.deletionWaitsFor == .scan)
    #expect(!launched.canDelete)

    library.letGo()
    await opening.value
    await scan.value
    #expect(launched.deletionWaitsFor == nil)
    #expect(launched.canDelete)
  }

  /// A Scan of a Photo added since the first, held mid-way, while the
  /// Photo Groups of the first show.
  @MainActor @Test(.waitLimit) func theDeletionWaitsWhileAScanRuns() async throws {
    let fixture = Fixture.reviewed
    let library = InMemoryPhotoLibrary(fixture.photos)
    let analyzer = WatchedAnalyzer(letThrough: fixture.photos.count)
    let model = LibraryModel(
      library: library, analyzer: analyzer, store: try SwiftDataStore(holding: fixture.decisions))
    await model.scan()
    library.change(
      to: fixture.photos + GeneratedPhoto.distinct(1, idPrefix: "added", firstSeed: 30))
    let scan = Task { await model.scan() }
    try #require(await eventually { analyzer.calls == fixture.photos.count + 1 })
    try #require(model.scanState == .running)
    try #require(model.photosToDelete.count == 4)

    #expect(model.deletionWaitsFor == .scan)
    #expect(!model.canDelete)
    #expect(await model.delete() == nil)
    #expect(library.deletionRequests.isEmpty)

    analyzer.letGo()
    await scan.value
    #expect(model.deletionWaitsFor == nil)
    #expect(model.canDelete)
  }

  // iOS's answer.

  @MainActor @Test func theDeletionAsksIOSOnceForAllItsPhotosAndSaysHowManyItDeleted()
    async throws
  {
    let (model, library, _) = try await scanned()

    let result = await model.delete()

    #expect(
      result
        == DeletionResult(answer: .deleted, photosDeleted: 4, photoGroupsSentBackForReview: []))
    #expect(library.deletionRequests == [Set(deletedOfTheSecond + deletedOfTheShots)])
    #expect(model.deletionStep == nil)
  }

  @MainActor @Test
  func onceDeletedThePhotoGroupsDeletedFromAreGoneWithTheirDecisionsAndTheDeletedPhotosAnalyses()
    async throws
  {
    let (model, library, store) = try await scanned()

    await model.delete()

    #expect(await library.photos().count == Fixture.reviewed.photos.count - 4)
    #expect(model.photoGroups.map(\.id) == [firstAndItsCopies])
    #expect(model.reviewedPhotoGroups.isEmpty)
    #expect(model.photosToDelete.isEmpty)
    #expect(!model.canDelete)
    #expect(try await store.decisions() == [])
    let deleted = Set(deletedOfTheSecond + deletedOfTheShots)
    #expect(
      Set(try await store.analyses().map(\.photoID))
        == Set(Fixture.reviewed.photos.map(\.photo.id)).subtracting(deleted))
    await model.waitUntilTheStoreKeepsWhatItShows()
    #expect(try await store.photoGroups().map(\.id) == [firstAndItsCopies])
  }

  /// The User kept the Photo Group to review whole with Keep All, the last
  /// to review, which starts the Celebration of the last review (spec 0006,
  /// The Celebrations), whose burst the Similar Photos tab played; the
  /// Deletion deletes from the other two, and leaves that one alone,
  /// reviewed, so that none is to review, as before it.
  @MainActor @Test func aDeletionThatLeavesNoneToReviewStartsNoCelebration() async throws {
    let (model, _, _) = try await scanned()
    await model.keepAll(firstAndItsCopies)
    try #require(model.burstOfTheLastReviewIsDue)
    model.markTheBurstOfTheLastReviewPlayed()

    #expect(await model.delete()?.photosDeleted == 4)

    #expect(model.reviewedPhotoGroups.map(\.id) == [firstAndItsCopies])
    #expect(model.showsAllPhotoGroupsReviewed)
    #expect(!model.burstOfTheLastReviewIsDue)
  }

  @MainActor @Test func afterANewLaunchThePhotoGroupsDeletedFromStayGone() async throws {
    let (model, library, store) = try await scanned()
    await model.delete()
    await model.waitUntilTheStoreKeepsWhatItShows()

    let launched = LibraryModel(library: library, analyzer: StandInAnalyzer(), store: store)
    await launched.open()

    #expect(launched.photoGroups.map(\.id) == [firstAndItsCopies])
    #expect(launched.reviewedPhotoGroups.isEmpty)
  }

  /// The User kept the edited copy of the second Photo beside its favorite
  /// copy: the Deletion deletes the second Photo alone, and the two that
  /// stay form a Photo Group of their own, a new one, which is to review,
  /// with the app's Suggestion, as no Decision of the User's applies to it.
  @MainActor @Test
  func theKeepersLeftOfAPhotoGroupDeletedFromFormANewOneToReviewWithTheSuggestion() async throws {
    let (favorite, edited) = ("favorites-and-edited-favorite", "favorites-and-edited-edited")
    let store = try SwiftDataStore()
    let model = LibraryModel(
      library: InMemoryPhotoLibrary(Fixture.reviewed.photos), analyzer: StandInAnalyzer(),
      store: store)
    await model.scan()
    await model.toggleKeeper(edited, in: secondAndItsCopies)
    await model.confirm(secondAndItsCopies)
    try #require(model.photosToDelete.map(\.id) == ["favorites-and-edited-2"])

    #expect(await model.delete()?.photosDeleted == 1)

    let left = try #require(model.photoGroups.first { $0.id == [favorite, edited] })
    #expect(!left.isReviewed)
    #expect(left.decision == nil)
    #expect(left.keepers == [favorite])
    #expect(model.reviewedPhotoGroups.isEmpty)
    #expect(model.photosToDelete.isEmpty)
    #expect(try await store.decisions() == [])
  }

  @MainActor @Test func whereTheUserDeclinesNothingChangesAndTheReviewsAreKept() async throws {
    let (model, library, store) = try await scanned(deleting: .answeredAtOnce(allowing: false))
    let photoGroups = model.photoGroups
    let decisions = try await store.decisions()
    let analyses = try await store.analyses()

    let result = await model.delete()

    #expect(
      result
        == DeletionResult(answer: .declined, photosDeleted: 0, photoGroupsSentBackForReview: []))
    #expect(library.deletionRequests.count == 1)
    #expect(await library.photos().count == Fixture.reviewed.photos.count)
    #expect(model.photoGroups == photoGroups)
    #expect(model.reviewedPhotoGroups.map(\.id) == [secondAndItsCopies, shots])
    #expect(model.canDelete)
    #expect(try await store.decisions() == decisions)
    #expect(try await store.analyses() == analyses)
  }

  /// While iOS asks, the User deletes the first Photo's favorite copy in
  /// Photos, which the library check after the failure drops, and whose
  /// Analysis its Check deletes, as it deletes that of every Photo gone: of
  /// the Photos the Deletion asked about, every Analysis stays.
  @MainActor @Test(.waitLimit)
  func whereIOSFailsTheModelGivesItsReasonReadsTheLibraryAgainAndChangesNothingItself()
    async throws
  {
    let (model, library, store) = try await scanned(deleting: .failsOnceAllowed(reason: "Busy"))
    let decisions = try await store.decisions()
    let analyses = try await store.analyses()
    let deleting = Task { await model.delete() }
    try #require(await eventually { library.isAskingToDelete })
    library.change(
      to: Fixture.reviewed.photos.filter { $0.photo.id != "favorites-and-edited-favorite-copy" })

    library.answerTheQuestionToDelete(allowing: true)

    #expect(
      await deleting.value
        == DeletionResult(
          answer: .failed(reason: "Busy"), photosDeleted: 0, photoGroupsSentBackForReview: []))
    #expect(
      model.photoGroups.map(\.id) == [
        secondAndItsCopies,
        ["favorites-and-edited-smaller-favorite-copy", "favorites-and-edited-1"], shots,
      ])
    #expect(model.reviewedPhotoGroups.map(\.id) == [secondAndItsCopies, shots])
    #expect(model.libraryCheck == .upToDate)
    #expect(try await store.decisions() == decisions)
    #expect(
      try await store.analyses()
        == analyses.filter { $0.photoID != "favorites-and-edited-favorite-copy" })
  }

  // Right before asking iOS.

  /// The reviewed Fixture's library as the User changed it after the model
  /// last read it: the Photo identified changed as given, or gone where
  /// `change` gives nil.
  private func reviewedPhotos(
    changing photoID: Photo.ID, _ change: (GeneratedPhoto) -> GeneratedPhoto?
  ) -> [GeneratedPhoto] {
    Fixture.reviewed.photos.compactMap { $0.photo.id == photoID ? change($0) : $0 }
  }

  /// What the User did to a Photo in Photos after the model last read the
  /// library, each a reason on its own to leave its Photo Group out of a
  /// Deletion.
  enum ChangeRightBeforeDeleting: String, CaseIterable, Sendable {
    case deleted
    case edited
    case markedAFavorite

    /// The Photo as the change leaves it; nil where it is gone.
    func applied(to photo: GeneratedPhoto) -> GeneratedPhoto? {
      switch self {
      case .deleted: nil
      case .edited: photo.edited()
      case .markedAFavorite: photo.changed(isFavorite: true)
      }
    }
  }

  /// The second Photo, which the Deletion would delete.
  @MainActor @Test(arguments: ChangeRightBeforeDeleting.allCases)
  func aReviewedPhotoGroupOneOfWhosePhotosChangedIsLeftOutAndComesBackForReview(
    _ change: ChangeRightBeforeDeleting
  ) async throws {
    let (model, library, store) = try await scanned()
    library.change(to: reviewedPhotos(changing: "favorites-and-edited-2", change.applied))

    let result = await model.delete()

    #expect(
      result
        == DeletionResult(
          answer: .deleted, photosDeleted: 2, photoGroupsSentBackForReview: [secondAndItsCopies]))
    #expect(library.deletionRequests == [Set(deletedOfTheShots)])
    #expect(model.reviewedPhotoGroups.isEmpty)
    #expect(model.photoGroupsToReview.count == 2)
    // With the app's Suggestion, as its Decision is gone.
    #expect(model.photoGroups.allSatisfy { $0.decision == nil })
    #expect(try await store.decisions() == [])
  }

  /// A model after a Scan of the reviewed Fixture's Photos, on a store in
  /// memory, whose library changes as given while the app is away, and the
  /// library given.
  @MainActor
  private func scannedChangingWhileAway(to photosWhileAway: [GeneratedPhoto]) async throws -> (
    model: LibraryModel, library: InMemoryPhotoLibrary
  ) {
    let library = InMemoryPhotoLibrary(
      Fixture.reviewed.photos, changingWhileTheAppIsAwayTo: photosWhileAway)
    let model = LibraryModel(
      library: library, analyzer: StandInAnalyzer(), store: try SwiftDataStore())
    await model.scan()
    try #require(model.photoGroups.map(\.id) == favoritesAndEditedPhotoGroups)
    return (model, library)
  }

  /// The User leaves the app and returns, as the app opens again and checks
  /// the library.
  @MainActor
  private func leaveAndReturn(_ model: LibraryModel, _ library: InMemoryPhotoLibrary) async throws {
    model.leaveTheForeground()
    library.appLeftTheForeground()
    await model.open()
    try #require(model.libraryCheck == .upToDate)
  }

  /// The User reviews the Photo Groups with Done, as their Suggestions keep
  /// the reviewed Fixture's Keepers, and then edits the second Photo in
  /// Photos while the app is away. The library check on the app's return
  /// reads the edited Photo, and the Deletion still finds it modified since
  /// the review.
  @MainActor @Test
  func aPhotoEditedInPhotosSinceTheReviewLeavesItsPhotoGroupOutThoughTheAppReadTheLibrarySince()
    async throws
  {
    let (model, library) = try await scannedChangingWhileAway(
      to: reviewedPhotos(changing: "favorites-and-edited-2") { $0.edited() })
    await model.confirm(secondAndItsCopies)
    await model.confirm(shots)
    try await leaveAndReturn(model, library)
    let second = model.photoGroups.first?.photos.first { $0.id == "favorites-and-edited-2" }
    try #require(second?.isEdited == true)
    try #require(model.photosToDelete.map(\.id) == deletedOfTheSecond + deletedOfTheShots)

    let result = await model.delete()

    #expect(
      result
        == DeletionResult(
          answer: .deleted, photosDeleted: 2, photoGroupsSentBackForReview: [secondAndItsCopies]))
    #expect(library.deletionRequests == [Set(deletedOfTheShots)])
  }

  /// The other side: the User edits the second Photo in Photos before they
  /// review its Photo Group, which they then see edited.
  @MainActor @Test func aPhotoEditedInPhotosBeforeTheReviewStaysInTheDeletion() async throws {
    let (model, library) = try await scannedChangingWhileAway(
      to: reviewedPhotos(changing: "favorites-and-edited-2") { $0.edited() })
    try await leaveAndReturn(model, library)
    await model.confirm(secondAndItsCopies)
    await model.confirm(shots)
    try #require(model.photosToDelete.map(\.id) == deletedOfTheSecond + deletedOfTheShots)

    let result = await model.delete()

    #expect(
      result
        == DeletionResult(answer: .deleted, photosDeleted: 4, photoGroupsSentBackForReview: []))
    #expect(library.deletionRequests == [Set(deletedOfTheSecond + deletedOfTheShots)])
  }

  @MainActor @Test func aKeeperThatBecameAFavoriteLeavesItsPhotoGroupInTheDeletion() async throws {
    let (model, library, _) = try await scanned()
    library.change(
      to: reviewedPhotos(changing: "favorites-and-edited-shot-3") { $0.changed(isFavorite: true) })

    let result = await model.delete()

    #expect(result?.photosDeleted == 4)
    #expect(result?.photoGroupsSentBackForReview == [])
  }

  @MainActor @Test func aChangeToAPhotoGroupToReviewChangesNothingOfTheDeletion() async throws {
    let (model, library, _) = try await scanned()
    library.change(to: reviewedPhotos(changing: "favorites-and-edited-1") { _ in nil })

    let result = await model.delete()

    #expect(result?.photosDeleted == 4)
    #expect(result?.photoGroupsSentBackForReview == [])
  }

  @MainActor @Test
  func whereEveryReviewedPhotoGroupChangedTheModelSaysNothingIsLeftAndAsksIOSNothing()
    async throws
  {
    let (model, library, _) = try await scanned(.reviewedAllChangingBeforeDeleting)

    let result = await model.delete()

    #expect(
      result
        == DeletionResult(
          answer: nil, photosDeleted: 0,
          photoGroupsSentBackForReview: [secondAndItsCopies, shots]))
    #expect(library.deletionRequests.isEmpty)
    #expect(model.reviewedPhotoGroups.isEmpty)
    #expect(model.photosToDelete.isEmpty)
    // The library check drops the shot that is gone.
    #expect(
      model.photoGroups.map(\.id) == [
        secondAndItsCopies, firstAndItsCopies,
        ["favorites-and-edited-shot-3", "favorites-and-edited-shot-2"],
      ])
    #expect(model.libraryCheck == .upToDate)
  }

  /// The reviewed-changing-before-deleting Fixture: its second Photo became
  /// a favorite.
  @MainActor @Test func aPhotoGroupSentBackForReviewStaysToReviewAfterANewLaunch() async throws {
    let (model, library, store) = try await scanned(.reviewedChangingBeforeDeleting)
    #expect(await model.delete()?.photoGroupsSentBackForReview == [secondAndItsCopies])
    await model.waitUntilTheStoreKeepsWhatItShows()

    let launched = LibraryModel(library: library, analyzer: StandInAnalyzer(), store: store)
    await launched.open()

    #expect(launched.photoGroups.map(\.id) == [secondAndItsCopies, firstAndItsCopies])
    #expect(launched.reviewedPhotoGroups.isEmpty)
    // Its favorite is a Keeper now.
    #expect(
      launched.photoGroups.first?.keepers == [
        "favorites-and-edited-favorite", "favorites-and-edited-2",
      ])
  }

  /// The reviewed-changing-before-deleting Fixture, whose second Photo
  /// became a favorite, where the User declines: the Photo Group that came
  /// back for review holds its Photos as the library holds them now, so that
  /// once the User reviewed it again, the next Deletion leaves it in.
  @MainActor @Test
  func aPhotoGroupThatCameBackForReviewWhereTheUserDeclinedStaysInTheNextDeletionOnceReviewed()
    async throws
  {
    let (model, library, _) = try await scanned(
      .reviewedChangingBeforeDeleting, deleting: .answeredAtOnce(allowing: false))
    try #require(await model.delete()?.photoGroupsSentBackForReview == [secondAndItsCopies])
    #expect(model.libraryCheck == .upToDate)
    #expect(
      model.photoGroups.first?.keepers == [
        "favorites-and-edited-favorite", "favorites-and-edited-2",
      ])

    await model.confirm(secondAndItsCopies)
    let again = await model.delete()

    #expect(
      again
        == DeletionResult(answer: .declined, photosDeleted: 0, photoGroupsSentBackForReview: []))
    #expect(
      library.deletionRequests.last == Set(["favorites-and-edited-edited"] + deletedOfTheShots))
  }

  // While it waits.

  @MainActor @Test(.waitLimit)
  func rightBeforeAskingTheModelSaysThatItReadsTheLibraryAgain() async throws {
    let fixture = Fixture.reviewed
    let inMemory = InMemoryPhotoLibrary(fixture.photos)
    // The Scan's reading passes; the Deletion's waits.
    let library = HeldLibrary(inMemory, letThrough: 1)
    let model = LibraryModel(
      library: library, analyzer: StandInAnalyzer(),
      store: try SwiftDataStore(holding: fixture.decisions))
    await model.scan()
    let deleting = Task { await model.delete() }
    try #require(await eventually { library.isHolding })

    #expect(model.deletionStep == .readingTheLibrary)
    #expect(!model.canDelete)
    #expect(!model.suggestsALaunch(at: .distantFuture))

    library.letGo()
    #expect(await deleting.value?.photosDeleted == 4)
    #expect(model.deletionStep == nil)
  }

  /// So that the Stand-ins' question, which shows while the model waits for
  /// iOS's answer, goes once answered.
  @MainActor @Test(.waitLimit)
  func onceIOSDeletedTheModelNoLongerWaitsAndSaysThatItReadsTheLibraryAgain() async throws {
    let fixture = Fixture.reviewed
    let inMemory = InMemoryPhotoLibrary(fixture.photos)
    // The Scan's reading and the Deletion's pass; the library check's after
    // iOS's answer waits.
    let library = HeldLibrary(inMemory, letThrough: 2)
    let model = LibraryModel(
      library: library, analyzer: StandInAnalyzer(),
      store: try SwiftDataStore(holding: fixture.decisions))
    await model.scan()
    let deleting = Task { await model.delete() }
    try #require(await eventually { library.isHolding })

    #expect(inMemory.deletionRequests.count == 1)
    #expect(model.deletionStep == .readingTheLibrary)
    #expect(!model.canDelete)

    library.letGo()
    #expect(await deleting.value?.photosDeleted == 4)
    #expect(model.deletionStep == nil)
  }

  @MainActor @Test(.waitLimit)
  func whileIOSAsksTheModelSaysThatItWaitsAndAsksNoMoreAndStartsNoScan() async throws {
    let (model, library, _) = try await scanned(deleting: .asks)
    let deleting = Task { await model.delete() }
    try #require(await eventually { library.isAskingToDelete })

    guard case .waitingForIOS(let photos, _) = model.deletionStep else {
      Issue.record("The model does not wait for iOS: \(String(describing: model.deletionStep))")
      return
    }
    #expect(photos == 4)
    #expect(!model.canDelete)
    #expect(await model.delete() == nil)
    #expect(!model.canStartScan)
    #expect(library.deletionRequests.count == 1)

    library.answerTheQuestionToDelete(allowing: true)
    #expect(await deleting.value?.photosDeleted == 4)
    #expect(model.deletionStep == nil)
    #expect(model.canStartScan)
  }

  /// Both sides of the 10 seconds after which the screen adds that the app
  /// may have to be launched again, at times given, without waiting for
  /// them; and none once iOS answered.
  @MainActor @Test(.waitLimit)
  func onlyAfterWaitingTenSecondsForIOSTheModelSuggestsALaunch() async throws {
    let (model, library, _) = try await scanned(deleting: .neverAsks)
    let deleting = Task { await model.delete() }
    try #require(await eventually { library.isAskingToDelete })
    guard case .waitingForIOS(_, let since) = model.deletionStep else {
      Issue.record("The model does not wait for iOS")
      return
    }

    #expect(!model.suggestsALaunch(at: since))
    #expect(!model.suggestsALaunch(at: since + 9.999))
    #expect(model.suggestsALaunch(at: since + 10))
    #expect(model.suggestsALaunch(at: since + 60))

    library.answerTheQuestionToDelete(allowing: false)
    #expect(await deleting.value?.answer == .declined)
    #expect(!model.suggestsALaunch(at: since + 60))
  }

  // The space it frees (spec 0002, Deletion): the sizes of the Photos to
  // delete, which the library knows from iOS 27 on, and not always. The
  // reviewed-with-sizes Fixture gives them, as the UI tests see them: the
  // four Photos a Deletion deletes take 2.4, 3.1, 2.8 and 2.7 MB, 11 MB
  // together, and every other Photo 2 MB.

  /// The reviewed-with-sizes Fixture's Photos, of which the library does not
  /// know the sizes of those identified.
  private func reviewedPhotos(withoutTheSizesOf unknown: Set<Photo.ID>) -> [GeneratedPhoto] {
    Fixture.reviewedWithSizes.photos.map { unknown.contains($0.photo.id) ? $0.sized(nil) : $0 }
  }

  @MainActor @Test func whereTheLibraryKnowsTheSizeOfEveryPhotoToDeleteItFreesAboutTheirSum()
    async throws
  {
    let (model, library, _) = try await scanned()
    library.change(to: reviewedPhotos(withoutTheSizesOf: []))

    #expect(await model.reclaimableSpace() == .about(bytes: 11_000_000))
  }

  /// Either side of the edge where the library knows every size: one of the
  /// four unknown, and three.
  @MainActor
  @Test(arguments: [
    (["favorites-and-edited-edited"], 7_900_000),
    (
      ["favorites-and-edited-2", "favorites-and-edited-edited", "favorites-and-edited-shot-1"],
      2_700_000
    ),
  ])
  func whereItDoesNotKnowTheSizeOfSomePhotosToDeleteItFreesAtLeastTheSumOfTheOthers(
    unknown: [Photo.ID], bytes: Int
  ) async throws {
    let (model, library, _) = try await scanned()
    library.change(to: reviewedPhotos(withoutTheSizesOf: Set(unknown)))

    #expect(await model.reclaimableSpace() == .atLeast(bytes: bytes))
  }

  /// As before iOS 27, where PhotoKit knows no size: the summary shows none.
  /// The sizes the library knows, of the Keepers and the Photos of the
  /// Photo Group not reviewed, count for nothing.
  @MainActor @Test func whereItKnowsTheSizeOfNoPhotoToDeleteThereIsNoSpaceToShow() async throws {
    let (model, library, _) = try await scanned()
    library.change(
      to: reviewedPhotos(withoutTheSizesOf: Set(deletedOfTheSecond + deletedOfTheShots)))

    #expect(await model.reclaimableSpace() == nil)
  }

  @MainActor @Test func withoutPhotosToDeleteThereIsNoSpaceToShow() async throws {
    let library = InMemoryPhotoLibrary(reviewedPhotos(withoutTheSizesOf: []))
    let model = LibraryModel(
      library: library, analyzer: StandInAnalyzer(), store: try SwiftDataStore())
    await model.scan()
    try #require(model.photosToDelete.isEmpty)

    #expect(await model.reclaimableSpace() == nil)
  }

  /// The reviewed Fixtures with sizes, on which the UI tests keep a
  /// screenshot of the summary.
  @MainActor
  @Test(arguments: [
    (Fixture.reviewedWithSizes, ReclaimableSpace?.some(.about(bytes: 11_000_000))),
    (.reviewedWithSomeSizes, .atLeast(bytes: 5_200_000)), (.reviewed, nil),
  ])
  func theReviewedFixturesFreeWhatTheirSizesSay(fixture: Fixture, space: ReclaimableSpace?)
    async throws
  {
    let (model, _, _) = try await scanned(fixture)

    #expect(await model.reclaimableSpace() == space)
  }
#endif
