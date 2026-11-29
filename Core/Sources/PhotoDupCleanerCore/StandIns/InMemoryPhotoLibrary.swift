#if DEBUG
  import CoreGraphics
  import Synchronization

  /// The Stand-in for the photo library (ADR 0003): it holds generated Photos
  /// in memory and hands them out as spec 0001 has the PhotoKit adapter hand
  /// out the real ones.
  public final class InMemoryPhotoLibrary: PhotoLibrary {
    public enum Error: Swift.Error, Equatable {
      case noSuchPhoto(Photo.ID)
    }

    private let generatedPhotos: [GeneratedPhoto]
    private let pace: Duration
    private let thumbnailsAskedFor = Mutex<[Photo.ID]>([])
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

    /// A library of the Photos given, which takes `pace` for each thumbnail,
    /// so that a Scan can be watched, and caught, as it runs. A thumbnail
    /// whose task is cancelled ends at once, without one.
    ///
    /// It starts with the Access given. Where that is not yet asked, the User
    /// grants `whenAsked` at once when the app asks for full Access, or,
    /// where that is nil, whatever they answer with `answer(_:)`, as in the
    /// Stand-ins' alert.
    public init(
      _ photos: [GeneratedPhoto], pace: Duration = .zero, access: LibraryAccess = .full,
      whenAsked: LibraryAccess? = .full
    ) {
      generatedPhotos = photos
      self.pace = pace
      answerWhenAsked = whenAsked
      state = Mutex(
        AccessState(
          access: access, selected: Set(photos.filter(\.isSelected).map(\.photo.id))))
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

    /// The Photos whose thumbnails were asked for, in the order asked, so that
    /// a test can tell which Photos a Scan read.
    public var thumbnailRequests: [Photo.ID] {
      thumbnailsAskedFor.withLock { $0 }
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
      generatedPhotos.filter { !$0.isHidden }.map(\.photo).sorted {
        $0.creationDate < $1.creationDate
      }
    }

    /// The Photos the Access lets the app read, as PhotoKit hands them out:
    /// none where it lets a Scan read nothing, under limited Access the
    /// selected ones, and under full Access every one.
    public func photos() async -> [Photo] {
      let (access, selected) = state.withLock { ($0.access, $0.selected) }
      guard access.letsAScanRead else { return [] }
      guard access == .limited else { return photosToPickFrom }
      return photosToPickFrom.filter { selected.contains($0.id) }
    }

    public func thumbnail(of photo: Photo) async throws -> CGImage {
      thumbnailsAskedFor.withLock { $0.append(photo.id) }
      guard let generated = generatedPhotos.first(where: { $0.photo.id == photo.id }) else {
        throw Error.noSuchPhoto(photo.id)
      }
      try await Task.sleep(for: pace)
      return generated.image.render(generated.photo.pixelSize.thumbnailSize)
    }
  }
#endif
