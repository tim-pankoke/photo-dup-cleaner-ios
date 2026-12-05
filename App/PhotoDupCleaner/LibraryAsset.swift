// The Readout exists in debug builds for the simulator only, and so does its
// Library tab.
#if DEBUG && targetEnvironment(simulator)
  import Photos

  /// One asset of the photo library, an image or a video, as PhotoKit holds
  /// it: what the Readout's Library tab lists, before the User does what the
  /// app offers on the Photo Groups screen that the Readout opens and after,
  /// so that a UI test sees that the app changes nothing in the library but
  /// what a deletion deletes (spec 0002, user story 63). It is read with
  /// PhotoKit itself, and not through the PhotoKit adapter, whose reading the
  /// test checks.
  ///
  /// It is nonisolated, as the PhotoKit adapter is.
  nonisolated struct LibraryAsset: Sendable {
    let id: String
    /// Whether it is a video, and not an image: the library holds no other
    /// kind of asset.
    let isVideo: Bool
    /// When the library last changed the asset, as by an edit; nil where
    /// PhotoKit gives no date.
    let modificationDate: Date?
    let isFavorite: Bool
    /// Whether it carries edits (`hasAdjustments`).
    let isEdited: Bool
    let isHidden: Bool

    /// Every asset of the library, images and videos and every frame of a
    /// burst, in creation order, and by identifier where two were created at
    /// once. It asks for hidden assets too, which PhotoKit hands out no more
    /// (`docs/research/vision-photokit-swiftdata-in-tests.md`), so that a
    /// Photo hidden since is missing from the list, and one shown again since
    /// is new in it.
    static func all() -> [LibraryAsset] {
      let options = PHFetchOptions()
      options.includeHiddenAssets = true
      options.includeAllBurstAssets = true
      let fetched = PHAsset.fetchAssets(with: options)
      return fetched.objects(at: IndexSet(integersIn: 0..<fetched.count))
        .sorted {
          ($0.creationDate ?? .distantPast, $0.localIdentifier)
            < ($1.creationDate ?? .distantPast, $1.localIdentifier)
        }
        .map(LibraryAsset.init)
    }

    private init(_ asset: PHAsset) {
      id = asset.localIdentifier
      isVideo = asset.mediaType == .video
      modificationDate = asset.modificationDate
      isFavorite = asset.isFavorite
      isEdited = asset.hasAdjustments
      isHidden = asset.isHidden
    }
  }
#endif
