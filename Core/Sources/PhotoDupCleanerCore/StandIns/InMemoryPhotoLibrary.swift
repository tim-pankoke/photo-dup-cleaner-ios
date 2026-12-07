#if DEBUG
  import CoreGraphics
  import Synchronization

  /// The Stand-in for the photo library (ADR 0003): it holds generated Photos
  /// in memory and hands them out as spec 0001 has the PhotoKit adapter hand
  /// out the real ones.
  public final class InMemoryPhotoLibrary: PhotoLibrary {
    public enum Error: Swift.Error, Equatable {
      case noSuchPhoto(Photo.ID)
      /// The Photo's thumbnail, or its Original, never comes.
      case unavailable(Photo.ID)
    }

    private struct Request {
      let photoID: Photo.ID
      let networkAccessAllowed: Bool
    }

    /// How the library answers the app's request to delete Photos, as iOS
    /// answers it with its question to the User (spec 0002, Deletion).
    public enum Deleting: Sendable, Hashable {
      /// The User answers at once, without a question that shows: allowing
      /// it, and the library deletes the Photos, or not.
      case answeredAtOnce(allowing: Bool)
      /// The library asks the User, in the Stand-ins' question, and waits for
      /// their answer (`answerTheQuestionToDelete(allowing:)`). Once allowed,
      /// it deletes the Photos.
      case asks
      /// The library asks as `asks` does, and once allowed fails with the
      /// reason given, and deletes nothing, as iOS may fail.
      case failsOnceAllowed(reason: String)
      /// The library never asks, and the request waits until the test
      /// answers it, as iOS never asks about some Photos (spec 0002, Further
      /// Notes): the Stand-ins' question never shows.
      case neverAsks

      /// The User's answer at once, allowing it or not; nil where the
      /// library waits for it (`answerTheQuestionToDelete(allowing:)`).
      var answerAtOnce: Bool? {
        switch self {
        case .answeredAtOnce(let allowing): allowing
        case .asks, .failsOnceAllowed, .neverAsks: nil
        }
      }

      /// Whether the Stand-ins' question shows while the library waits for
      /// the User's answer: where it asks, not where it never does.
      var showsTheQuestion: Bool {
        switch self {
        case .asks, .failsOnceAllowed: true
        case .answeredAtOnce, .neverAsks: false
        }
      }

      /// The reason the library fails with once the User allowed it; nil
      /// where it then deletes the Photos.
      var failureReason: String? {
        switch self {
        case .failsOnceAllowed(let reason): reason
        case .answeredAtOnce, .asks, .neverAsks: nil
        }
      }
    }

    /// The requests to delete Photos the app made, and those that wait for
    /// the User's answer.
    private struct Deletions {
      var requests: [Set<Photo.ID>] = []
      var waiting: [CheckedContinuation<Bool, Never>] = []
    }

    private let generatedPhotos: Mutex<[GeneratedPhoto]>
    /// The Photos the library holds once the app first left the foreground,
    /// until then; nil once it did, or where it never changes so.
    private let photosOnceTheAppLeft: Mutex<[GeneratedPhoto]?>
    /// How long the library takes each time it hands out its Photos, so
    /// that a test can tell what the launch arguments chose.
    public let readingPace: Duration
    private let pace: Duration
    /// How long the library takes for each Original, so that a test can tell
    /// what the launch arguments chose.
    public let originalPace: Duration
    private let thumbnailsAskedFor = Mutex<[Request]>([])
    private let originalsAskedFor = Mutex<[Photo.ID]>([])
    /// How many of the Photos it hands out, in creation order, the library
    /// hands out the thumbnails of before it holds back the rest; nil where
    /// it holds back none, as once a request it held back was cancelled, or
    /// the app left the foreground while it held one back.
    private let holdsAfter: Mutex<Int?>
    /// The requests it holds back, by their turn, until their task is
    /// cancelled or the app leaves the foreground after it held one back.
    private let held = Mutex(HeldRequests())

    /// The requests the library holds back.
    private struct HeldRequests {
      /// How many requests it held back so far.
      var turns = 0
      var waiting: [Int: CheckedContinuation<Void, Never>] = [:]
      /// Whether the app left the foreground, which ends every hold.
      var areLetGo = false
    }
    /// The Access the User grants at once when the app asks, or nil where
    /// they answer only with `answer(_:)`.
    private let answerWhenAsked: LibraryAccess?
    private let state: Mutex<AccessState>
    /// The Photos the library holds once the app first read Photos by their
    /// identifiers, until then; nil once it did, or where it never changes
    /// so.
    private let photosRightBeforeDeleting: Mutex<[GeneratedPhoto]?>
    private let deleting: Deleting
    private let deletions = Mutex(Deletions())

    /// What the User has let the app read, and how often the app asked.
    private struct AccessState {
      var access: LibraryAccess
      /// The Photos the User selected for limited Access.
      var selected: Set<Photo.ID>
      var requests = 0
      /// The requests for full Access that wait for the User's answer.
      var waiting: [CheckedContinuation<LibraryAccess, Never>] = []
    }

    /// A library of the Photos given, which takes `pace` for each request of
    /// a thumbnail, so that a Scan can be watched, and caught, as it runs: a
    /// thumbnail that comes only with network access takes it twice. A
    /// thumbnail whose task is cancelled ends at once, without one. Each
    /// Original takes `originalPace`, and not `pace`, so that the full-screen
    /// view can be watched while it loads, as while iOS fetches one from
    /// iCloud Photos; one that never comes takes it before it fails, and one
    /// whose task is cancelled ends at once, as once the view closes.
    ///
    /// It takes `readingPace` each time it hands out its Photos, so that the
    /// app's library check can be watched while it reads them, as it can on
    /// a large library.
    ///
    /// Where `photosWhileAway` are given, the library holds them, in place of
    /// those given first, from the first time the app leaves the foreground
    /// (`appLeftTheForeground()`), as where the User deletes, edits or adds
    /// Photos in Photos while the app is away.
    ///
    /// Where `photosBeforeDeleting` are given, the library holds them, in
    /// place of those it holds, from the first time the app reads Photos by
    /// their identifiers (`photos(identifiedBy:)`), which the Library Model
    /// does only right before it asks to delete Photos: as where the User
    /// edits, favorites or deletes a Photo in Photos, on another device with
    /// iCloud Photos too, after the app last read the library.
    ///
    /// It answers each request to delete Photos as `deleting` says: by
    /// default, the User allows it at once.
    ///
    /// It starts with the Access given. Where that is not yet asked, the User
    /// grants `whenAsked` at once when the app asks for full Access, or,
    /// where that is nil, whatever they answer with `answer(_:)`, as in the
    /// Stand-ins' alert.
    ///
    /// `holdingAfter` n, it hands out the thumbnails of the first n Photos,
    /// in creation order, and holds back the request of every later Photo
    /// until its task is cancelled, which then ends without one, or until the
    /// app leaves the foreground (`appLeftTheForeground()`), which hands it
    /// out at the pace. So a Scan stops once it is done with n Photos and
    /// stays running, however slow the machine, until it is cancelled or
    /// paused, or goes on in the background. Once a request it held back was
    /// cancelled, or the app left while it held one back, the library holds
    /// back none, so that the Scans after that run at the pace.
    public init(
      _ photos: [GeneratedPhoto],
      changingWhileTheAppIsAwayTo photosWhileAway: [GeneratedPhoto]? = nil,
      changingRightBeforeDeletingTo photosBeforeDeleting: [GeneratedPhoto]? = nil,
      readingPace: Duration = .zero, pace: Duration = .zero, originalPace: Duration = .zero,
      access: LibraryAccess = .full, whenAsked: LibraryAccess? = .full,
      holdingAfter held: Int? = nil, deleting: Deleting = .answeredAtOnce(allowing: true)
    ) {
      generatedPhotos = Mutex(photos)
      photosOnceTheAppLeft = Mutex(photosWhileAway)
      photosRightBeforeDeleting = Mutex(photosBeforeDeleting)
      self.deleting = deleting
      self.readingPace = readingPace
      self.pace = pace
      self.originalPace = originalPace
      holdsAfter = Mutex(held)
      answerWhenAsked = whenAsked
      state = Mutex(
        AccessState(
          access: access, selected: Set(photos.filter(\.isSelected).map(\.photo.id))))
    }

    /// A library of the Fixture's Photos, which changes as the Fixture does:
    /// to its Photos for while the app is away, and to those for right
    /// before deleting, where it has some. The rest is as
    /// `init(_:changingWhileTheAppIsAwayTo:changingRightBeforeDeletingTo:readingPace:pace:originalPace:access:whenAsked:holdingAfter:deleting:)`
    /// has it, but that the library starts with the Fixture's Access unless
    /// another is given.
    public convenience init(
      fixture: Fixture, readingPace: Duration = .zero, pace: Duration = .zero,
      originalPace: Duration = .zero, access: LibraryAccess? = nil,
      whenAsked: LibraryAccess? = .full, holdingAfter held: Int? = nil,
      deleting: Deleting = .answeredAtOnce(allowing: true)
    ) {
      self.init(
        fixture.photos, changingWhileTheAppIsAwayTo: fixture.photosWhileAway,
        changingRightBeforeDeletingTo: fixture.photosBeforeDeleting, readingPace: readingPace,
        pace: pace, originalPace: originalPace, access: access ?? fixture.access,
        whenAsked: whenAsked, holdingAfter: held, deleting: deleting)
    }

    /// Holds the Photos given from now on, in place of those it held, as the
    /// library does after the User adds, edits or deletes Photos between
    /// Scans. It keeps the selection for limited Access as it is, and under
    /// limited Access hands out those selected that it still holds.
    public func change(to photos: [GeneratedPhoto]) {
      generatedPhotos.withLock { $0 = photos }
    }

    /// Tells the library that the app left the foreground: the first time,
    /// it holds the Photos given for while the app is away, where some were
    /// given. Where it has held back a thumbnail, it holds back none from
    /// then on, and hands out those it holds back, at the pace, as a Scan
    /// that goes on in the background asks for them; a hold that held back
    /// nothing yet holds on, for a Scan or Check after the app's return.
    public func appLeftTheForeground() {
      let whileAway = photosOnceTheAppLeft.withLock { photos in
        defer { photos = nil }
        return photos
      }
      if let whileAway { change(to: whileAway) }
      let waiting = held.withLock { held -> [CheckedContinuation<Void, Never>]? in
        guard held.turns > 0, !held.areLetGo else { return nil }
        held.areLetGo = true
        defer { held.waiting = [:] }
        return Array(held.waiting.values)
      }
      guard let waiting else { return }
      holdsAfter.withLock { $0 = nil }
      for request in waiting {
        request.resume()
      }
    }

    public var access: LibraryAccess {
      state.withLock { $0.access }
    }

    /// How often the app asked for full Access, whether or not the User had
    /// been asked before, so that a test can tell when the app asks.
    public var fullAccessRequests: Int {
      state.withLock { $0.requests }
    }

    /// Changes the Access without asking, as the User does in Settings.
    public func changeAccess(to access: LibraryAccess) {
      state.withLock { $0.access = access }
    }

    /// The Accesses the User chooses between on the app's page in Settings,
    /// in iOS's order: none, limited and full. There is none to choose before
    /// the app asked, and none under restricted Access, which something other
    /// than the User sets, such as Screen Time.
    public var accessesToChooseInSettings: [LibraryAccess] {
      switch access {
      case .notYetAsked, .restricted: []
      case .denied, .limited, .full: [.denied, .limited, .full]
      }
    }

    public func requestFullAccess() async -> LibraryAccess {
      await withCheckedContinuation { continuation in
        let access: LibraryAccess? = state.withLock { state in
          state.requests += 1
          if state.access == .notYetAsked, let answerWhenAsked {
            state.access = answerWhenAsked
          }
          guard state.access == .notYetAsked else { return state.access }
          state.waiting.append(continuation)
          return nil
        }
        if let access { continuation.resume(returning: access) }
      }
    }

    /// Answers the app's request for full Access, as the User does in iOS's
    /// alert: where they have not yet been asked, or are being asked, it
    /// grants the Access given, and every request waiting returns it. Where
    /// they answered before, it changes nothing.
    public func answer(_ access: LibraryAccess) {
      let waiting = state.withLock { state -> [CheckedContinuation<LibraryAccess, Never>] in
        guard state.access == .notYetAsked else { return [] }
        state.access = access
        defer { state.waiting = [] }
        return state.waiting
      }
      for request in waiting {
        request.resume(returning: access)
      }
    }

    /// The Photos whose thumbnails were asked for, in the order asked, so
    /// that a test can tell which Photos a Scan read.
    public var thumbnailRequests: [Photo.ID] {
      thumbnailsAskedFor.withLock { $0.filter { !$0.networkAccessAllowed }.map(\.photoID) }
    }

    /// The Photos whose thumbnails the library asked for again with network
    /// access, since none came without, in the order asked, so that a test
    /// can tell which Photos it would have fetched from iCloud.
    public var thumbnailRequestsWithNetworkAccess: [Photo.ID] {
      thumbnailsAskedFor.withLock { $0.filter(\.networkAccessAllowed).map(\.photoID) }
    }

    /// The Photos the User selected for limited Access.
    public var selectedPhotoIDs: Set<Photo.ID> {
      state.withLock { $0.selected }
    }

    /// Selects the Photos given for limited Access in place of those selected
    /// before, as the User does in iOS's picker.
    public func select(_ ids: Set<Photo.ID>) {
      state.withLock { $0.selected = ids }
    }

    /// The Photos the picker offers to select: every one but the hidden ones,
    /// in creation order, whatever the Access.
    public var photosToPickFrom: [Photo] {
      generatedPhotos.withLock { $0 }.filter { !$0.isHidden }.map(\.photo).sorted {
        $0.creationDate < $1.creationDate
      }
    }

    /// The Photos the Access lets the app read, after the reading pace; at
    /// once where the task is cancelled.
    public func photos() async -> [Photo] {
      if readingPace > .zero { try? await Task.sleep(for: readingPace) }
      return handedOut()
    }

    /// The Photos of those identified that the Access lets the app read,
    /// after the reading pace, as `photos()` hands them out. The first time,
    /// the library first holds the Photos given for right before deleting,
    /// where some were given.
    public func photos(identifiedBy photoIDs: Set<Photo.ID>) async -> [Photo] {
      let beforeDeleting = photosRightBeforeDeleting.withLock { photos in
        defer { photos = nil }
        return photos
      }
      if let beforeDeleting { change(to: beforeDeleting) }
      return await photos().filter { photoIDs.contains($0.id) }
    }

    /// The sizes of the Photos of those identified that the library holds,
    /// where it knows them (`GeneratedPhoto.size`).
    public func sizes(of photoIDs: Set<Photo.ID>) async -> [Photo.ID: Int] {
      var sizes: [Photo.ID: Int] = [:]
      for generated in generatedPhotos.withLock({ $0 }) where photoIDs.contains(generated.photo.id)
      {
        sizes[generated.photo.id] = generated.size
      }
      return sizes
    }

    /// Answers the request to delete the Photos identified as `deleting`
    /// says, after it noted the request (`deletionRequests`): once allowed,
    /// it deletes those of them it holds, or fails where it fails once
    /// allowed; otherwise it deletes nothing.
    public func delete(_ photoIDs: Set<Photo.ID>) async -> DeletionAnswer {
      deletions.withLock { $0.requests.append(photoIDs) }
      let allowed =
        if let atOnce = deleting.answerAtOnce {
          atOnce
        } else {
          await withCheckedContinuation { continuation in
            deletions.withLock { $0.waiting.append(continuation) }
          }
        }
      guard allowed else { return .declined }
      if let reason = deleting.failureReason { return .failed(reason: reason) }
      generatedPhotos.withLock { $0.removeAll { photoIDs.contains($0.photo.id) } }
      return .deleted
    }

    /// The Photos of each request to delete Photos the app made, in the
    /// order made, so that a test can tell how often the app asked, and
    /// about which Photos.
    public var deletionRequests: [Set<Photo.ID>] {
      deletions.withLock { $0.requests }
    }

    /// Whether a request to delete Photos waits for the User's answer.
    public var isAskingToDelete: Bool {
      deletions.withLock { !$0.waiting.isEmpty }
    }

    /// Whether the Stand-ins' question shows while a request to delete
    /// Photos waits for the User's answer: where the library asks, and not
    /// where it never does, or the User answers at once.
    public var showsTheQuestionToDelete: Bool {
      deleting.showsTheQuestion
    }

    /// Answers every request to delete Photos that waits, as the User does in
    /// the Stand-ins' question with "Delete", allowing it, or "Don't Allow".
    public func answerTheQuestionToDelete(allowing: Bool) {
      let waiting = deletions.withLock { deletions in
        defer { deletions.waiting = [] }
        return deletions.waiting
      }
      for request in waiting {
        request.resume(returning: allowing)
      }
    }

    /// The Photos the Access lets the app read, as PhotoKit hands them out:
    /// none where it lets a Scan read nothing, under limited Access the
    /// selected ones, and under full Access every one.
    private func handedOut() -> [Photo] {
      let (access, selected) = state.withLock { ($0.access, $0.selected) }
      guard access.letsAScanRead else { return [] }
      guard access == .limited else { return photosToPickFrom }
      return photosToPickFrom.filter { selected.contains($0.id) }
    }

    /// Asks for the thumbnail as the PhotoKit adapter asks
    /// (`Thumbnail.onTheIPhoneOrFromICloud(_:)`): without network access
    /// first, and again with it where none came. Each request takes the pace.
    public func thumbnail(of photo: Photo) async throws -> Thumbnail {
      let generated = generated(photo)
      let thumbnail = try await Thumbnail.onTheIPhoneOrFromICloud { networkAccessAllowed in
        record(photo.id, networkAccessAllowed: networkAccessAllowed)
        guard let generated else { throw Error.noSuchPhoto(photo.id) }
        if !networkAccessAllowed, holds(photo) {
          await untilCancelledOrLetGo()
          if Task.isCancelled {
            holdsAfter.withLock { $0 = nil }
            throw CancellationError()
          }
        }
        try await Task.sleep(for: pace)
        let comes =
          switch generated.availability {
          case .onTheIPhone, .originalUnavailable: true
          case .onlyInICloud: networkAccessAllowed
          case .unavailable: false
          }
        return comes ? thumbnailImage(of: generated) : nil
      }
      guard let thumbnail else { throw Error.unavailable(photo.id) }
      return thumbnail
    }

    /// The Photo's own image at its pixel size, which comes from the iPhone
    /// or from iCloud Photos alike, since the library asks for it with
    /// network access allowed, and not where only iCloud Photos holds it
    /// while the iPhone is offline (`unavailable`, `originalUnavailable`). It
    /// takes the Original pace, before it fails too.
    public func original(of photo: Photo) async throws -> CGImage {
      originalsAskedFor.withLock { $0.append(photo.id) }
      guard let generated = generated(photo) else { throw Error.noSuchPhoto(photo.id) }
      try await Task.sleep(for: originalPace)
      switch generated.availability {
      case .onTheIPhone, .onlyInICloud: break
      case .unavailable, .originalUnavailable: throw Error.unavailable(photo.id)
      }
      return generated.image.render(generated.photo.pixelSize)
    }

    /// The Photos whose Originals were asked for, in the order asked, so that
    /// a test can tell that a Scan asks for none.
    public var originalRequests: [Photo.ID] {
      originalsAskedFor.withLock { $0 }
    }

    /// The generated Photo the library holds of the Photo's identifier, or nil
    /// where it holds none, as once the Photo was deleted.
    private func generated(_ photo: Photo) -> GeneratedPhoto? {
      generatedPhotos.withLock { photos in
        photos.first { $0.photo.id == photo.id }
      }
    }

    /// Returns once its task is cancelled, or once the app has left the
    /// foreground: at once, where either came already.
    private func untilCancelledOrLetGo() async {
      let turn = held.withLock { held in
        held.turns += 1
        return held.turns
      }
      await withTaskCancellationHandler {
        await withCheckedContinuation { request in
          let goesOn = held.withLock { held in
            guard !held.areLetGo, !Task.isCancelled else { return true }
            held.waiting[turn] = request
            return false
          }
          if goesOn { request.resume() }
        }
      } onCancel: {
        held.withLock { $0.waiting.removeValue(forKey: turn) }?.resume()
      }
    }

    /// Whether the library holds back the Photo's thumbnail: one of a Photo it
    /// hands out after the first `holdsAfter`, in creation order.
    private func holds(_ photo: Photo) -> Bool {
      guard let held = holdsAfter.withLock({ $0 }),
        let position = handedOut().firstIndex(where: { $0.id == photo.id })
      else { return false }
      return position >= held
    }

    private func record(_ photoID: Photo.ID, networkAccessAllowed: Bool) {
      thumbnailsAskedFor.withLock {
        $0.append(Request(photoID: photoID, networkAccessAllowed: networkAccessAllowed))
      }
    }

    private func thumbnailImage(of generated: GeneratedPhoto) -> CGImage {
      generated.image.render(generated.photo.pixelSize.thumbnailSize)
    }
  }
#endif
