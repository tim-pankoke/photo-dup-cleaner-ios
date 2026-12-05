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

    private let generatedPhotos: Mutex<[GeneratedPhoto]>
    /// The Photos the library holds once the app first left the foreground,
    /// until then; nil once it did, or where it never changes so.
    private let photosOnceTheAppLeft: Mutex<[GeneratedPhoto]?>
    /// How long the library takes each time it hands out its Photos, so
    /// that a test can tell what the launch arguments chose.
    public let readingPace: Duration
    private let pace: Duration
    private let originalPace: Duration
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
      changingWhileTheAppIsAwayTo photosWhileAway: [GeneratedPhoto]? =
        nil, readingPace: Duration = .zero, pace: Duration = .zero, originalPace: Duration = .zero,
      access: LibraryAccess = .full, whenAsked: LibraryAccess? = .full,
      holdingAfter held: Int? = nil
    ) {
      generatedPhotos = Mutex(photos)
      photosOnceTheAppLeft = Mutex(photosWhileAway)
      self.readingPace = readingPace
      self.pace = pace
      self.originalPace = originalPace
      holdsAfter = Mutex(held)
      answerWhenAsked = whenAsked
      state = Mutex(
        AccessState(
          access: access, selected: Set(photos.filter(\.isSelected).map(\.photo.id))))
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
