#if DEBUG
  import Foundation

  /// A Photo of the in-memory library: its values as the library hands them
  /// out, the image it shows, generated in code, whether it is hidden, and
  /// where the library finds its thumbnail, whether the User selected it for
  /// limited Access, and its size, where the library knows it.
  public struct GeneratedPhoto: Sendable {
    /// Where the in-memory library finds a Photo's thumbnail and its
    /// Original, as PhotoKit finds a real one on the iPhone or in iCloud
    /// Photos.
    public enum Availability: Sendable, Hashable {
      /// On the iPhone: its thumbnail comes with or without network access,
      /// and so does its Original.
      case onTheIPhone
      /// Only in iCloud Photos, as with "Optimize iPhone Storage": its
      /// thumbnail comes only with network access, and its Original, which
      /// the library asks for with network access allowed, comes.
      case onlyInICloud
      /// Nowhere the library can reach: its thumbnail does not come, even
      /// with network access, nor does its Original, as for a Photo only in
      /// iCloud while the iPhone is offline.
      case unavailable
      /// On the iPhone only as its thumbnail, as with "Optimize iPhone
      /// Storage", and its Original only in iCloud Photos while the iPhone is
      /// offline: its thumbnail comes without network access, and its
      /// Original never.
      case originalUnavailable
    }

    public let photo: Photo
    public private(set) var image: GeneratedImage
    /// A hidden Photo stays in the in-memory library but is never handed out,
    /// as spec 0001 has the PhotoKit adapter hand out none.
    public private(set) var isHidden: Bool
    public private(set) var availability: Availability
    /// Whether the User selected the Photo in iOS's picker when the in-memory
    /// library starts: under limited Access, it hands out only those.
    public private(set) var isSelected: Bool
    /// Its size in bytes, the sum of its resources, as the library hands it
    /// out (`PhotoLibrary.sizes(of:)`); nil where the library does not know
    /// it, as PhotoKit knows none before iOS 27.
    public private(set) var size: Int?

    public init(
      _ photo: Photo, image: GeneratedImage, isHidden: Bool = false,
      availability: Availability = .onTheIPhone, isSelected: Bool = false, size: Int? = nil
    ) {
      self.photo = photo
      self.image = image
      self.isHidden = isHidden
      self.availability = availability
      self.isSelected = isSelected
      self.size = size
    }

    /// The same Photo, hidden.
    public func hidden() -> GeneratedPhoto {
      var hidden = self
      hidden.isHidden = true
      return hidden
    }

    /// The same Photo, selected for limited Access.
    public func selected() -> GeneratedPhoto {
      var selected = self
      selected.isSelected = true
      return selected
    }

    /// The same Photo, of the size in bytes given, or of a size the library
    /// does not know, where it is nil.
    public func sized(_ size: Int?) -> GeneratedPhoto {
      var sized = self
      sized.size = size
      return sized
    }

    /// The same Photo, only in iCloud Photos.
    public func onlyInICloud() -> GeneratedPhoto {
      with(.onlyInICloud)
    }

    /// The same Photo, with a thumbnail that never comes.
    public func unavailable() -> GeneratedPhoto {
      with(.unavailable)
    }

    /// The same Photo, with a thumbnail that comes and an Original that never
    /// comes.
    public func originalUnavailable() -> GeneratedPhoto {
      with(.originalUnavailable)
    }

    /// The same Photo, as the library hands it out once the User changed it,
    /// with the values given in place of its own: edited, cropped, or marked
    /// a favorite. It keeps its image, unless given another, as a crop so
    /// heavy that it shows something else gives it, and where the library
    /// finds it, whether it is hidden or selected, and its size.
    public func changed(
      modificationDate: Date? = nil, pixelSize: PixelSize? = nil, isFavorite: Bool? = nil,
      isEdited: Bool? = nil, isScreenshot: Bool? = nil, image: GeneratedImage? = nil
    ) -> GeneratedPhoto {
      GeneratedPhoto(
        Photo(
          id: photo.id, creationDate: photo.creationDate,
          modificationDate: modificationDate ?? photo.modificationDate,
          pixelSize: pixelSize ?? photo.pixelSize, isFavorite: isFavorite ?? photo.isFavorite,
          isEdited: isEdited ?? photo.isEdited, isScreenshot: isScreenshot ?? photo.isScreenshot),
        image: image ?? self.image, isHidden: isHidden, availability: availability,
        isSelected: isSelected, size: size)
    }

    /// The same Photo, edited the given seconds after it was last modified.
    public func edited(after seconds: TimeInterval = 3_600) -> GeneratedPhoto {
      changed(modificationDate: photo.modificationDate + seconds, isEdited: true)
    }

    /// The same Photo, showing a single gray level all over, which the
    /// Stand-in analyzer cannot analyze, as Vision cannot analyze every Photo.
    public func unanalyzable() -> GeneratedPhoto {
      var unanalyzable = self
      unanalyzable.image = .flat(gray: 0.5)
      return unanalyzable
    }

    /// A copy of the Photo as another Photo of the library, identified as
    /// given: its image saved again at the date and the pixel size given, as
    /// a Photo saved again from a messenger is, and never edited since. It is
    /// on the iPhone.
    public func copy(id: Photo.ID, savedAt date: Date, pixelSize: PixelSize) -> GeneratedPhoto {
      .taken(id: id, at: date, image: image, pixelSize: pixelSize)
    }

    /// A Photo identified as given, of the image given, taken at the date
    /// given and never edited since, at the pixel size given, by default that
    /// of a Photo from an iPhone's camera; or a screenshot. It is on the
    /// iPhone.
    public static func taken(
      id: Photo.ID, at date: Date, image: GeneratedImage, pixelSize: PixelSize = cameraSize,
      isScreenshot: Bool = false
    ) -> GeneratedPhoto {
      GeneratedPhoto(
        Photo(
          id: id, creationDate: date, modificationDate: date, pixelSize: pixelSize,
          isScreenshot: isScreenshot),
        image: image)
    }

    /// The pixel size of a Photo from an iPhone's camera.
    public static let cameraSize = PixelSize(width: 4032, height: 3024)

    /// The pixel size of a screenshot of an iPhone 17.
    public static let screenSize = PixelSize(width: 1206, height: 2622)

    /// The same Photo, found where the availability given says.
    private func with(_ availability: Availability) -> GeneratedPhoto {
      var moved = self
      moved.availability = availability
      return moved
    }

    /// `count` Photos with different images, each taken an hour after the
    /// one before and never edited, identified as `<idPrefix>-1` and so on.
    /// Their images are drawn from the seeds `firstSeed` onwards, so that two
    /// calls whose seeds overlap give copies of the same images.
    public static func distinct(
      _ count: Int, idPrefix: String, firstSeed: UInt64 = 1, pixelSize: PixelSize = cameraSize
    ) -> [GeneratedPhoto] {
      (0..<count).map { index in
        .taken(
          id: "\(idPrefix)-\(index + 1)", at: firstDate + Double(index) * 3_600,
          image: GeneratedImage(seed: firstSeed + UInt64(index)), pixelSize: pixelSize)
      }
    }

    /// When the first of the generated Photos was taken: 1 June 2026, 10:00 UTC.
    public static let firstDate = Date(timeIntervalSince1970: 1_780_308_000)
  }
#endif
