#if DEBUG
  import Foundation

  /// A Photo of the in-memory library: its values as the library hands them
  /// out, the image it shows, generated in code, whether it is hidden, and
  /// whether the User selected it for limited Access.
  public struct GeneratedPhoto: Sendable {
    public let photo: Photo
    public let image: GeneratedImage
    /// A hidden Photo stays in the in-memory library but is never handed out,
    /// as spec 0001 has the PhotoKit adapter hand out none.
    public let isHidden: Bool
    /// Whether the User selected the Photo in iOS's picker when the in-memory
    /// library starts: under limited Access, it hands out only those.
    public let isSelected: Bool

    public init(
      _ photo: Photo, image: GeneratedImage, isHidden: Bool = false, isSelected: Bool = false
    ) {
      self.photo = photo
      self.image = image
      self.isHidden = isHidden
      self.isSelected = isSelected
    }

    /// The same Photo, hidden.
    public func hidden() -> GeneratedPhoto {
      GeneratedPhoto(photo, image: image, isHidden: true, isSelected: isSelected)
    }

    /// The same Photo, selected for limited Access.
    public func selected() -> GeneratedPhoto {
      GeneratedPhoto(photo, image: image, isHidden: isHidden, isSelected: true)
    }

    /// `count` Photos with different images, each taken an hour after the
    /// one before and never edited, identified as `<idPrefix>-1` and so on.
    /// Their images are drawn from the seeds `firstSeed` onwards, so that two
    /// calls whose seeds overlap give copies of the same images.
    public static func distinct(
      _ count: Int, idPrefix: String, firstSeed: UInt64 = 1,
      pixelSize: PixelSize = PixelSize(width: 4032, height: 3024)
    ) -> [GeneratedPhoto] {
      (0..<count).map { index in
        let created = firstDate + Double(index) * 3_600
        return GeneratedPhoto(
          Photo(
            id: "\(idPrefix)-\(index + 1)", creationDate: created, modificationDate: created,
            pixelSize: pixelSize),
          image: GeneratedImage(seed: firstSeed + UInt64(index)))
      }
    }

    /// When the first of the generated Photos was taken: 1 June 2026, 10:00 UTC.
    public static let firstDate = Date(timeIntervalSince1970: 1_780_308_000)
  }
#endif
