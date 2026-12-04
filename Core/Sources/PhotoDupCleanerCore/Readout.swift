#if DEBUG
  /// What the Readout lists of a photo library (GLOSSARY.md): each Photo the
  /// library hands out, in its order, with the thumbnail and the Original the
  /// library hands out of it, and its size, where the library knows it. The
  /// app's Readout reads the simulator's own library through the PhotoKit
  /// adapter, with the Seed in it, so that a UI test checks the adapter
  /// (`App/PhotoDupCleaner/ReadoutView.swift`). Debug builds alone contain it.
  public enum Readout {
    /// One Photo, as the library hands it out.
    public struct Entry: Sendable, Hashable {
      public let photo: Photo
      /// The size of the Photo's thumbnail, and which request brought it, or
      /// why none came.
      public let thumbnail: Result<ThumbnailSize, Failure>
      /// The size of the Photo's Original, or why none came.
      public let original: Result<PixelSize, Failure>
      /// The Photo's size in bytes, as the library hands it out
      /// (`PhotoLibrary.sizes(of:)`); nil where it does not know it.
      public let size: Int?
    }

    /// The size of a thumbnail the library handed out, and whether it came
    /// only with network access, from iCloud Photos.
    public struct ThumbnailSize: Sendable, Hashable {
      public let size: PixelSize
      public let fetchedFromICloud: Bool

      public init(size: PixelSize, fetchedFromICloud: Bool) {
        self.size = size
        self.fetchedFromICloud = fetchedFromICloud
      }
    }

    /// Why the library handed out no image: the error it threw, as text.
    public struct Failure: Error, Hashable {
      public let description: String
    }

    /// Each Photo the library hands out, in its order, with its thumbnail and
    /// its Original, which it asks for one after the other, and its size. None
    /// for a library that hands out none.
    public static func read(_ library: some PhotoLibrary) async -> [Entry] {
      var entries: [Entry] = []
      let photos = await library.photos()
      let sizes = await library.sizes(of: Set(photos.map(\.id)))
      for photo in photos {
        let thumbnail = await result {
          let thumbnail = try await library.thumbnail(of: photo)
          return ThumbnailSize(
            size: PixelSize(of: thumbnail.image), fetchedFromICloud: thumbnail.fetchedFromICloud)
        }
        let original = await result { PixelSize(of: try await library.original(of: photo)) }
        entries.append(
          Entry(photo: photo, thumbnail: thumbnail, original: original, size: sizes[photo.id]))
      }
      return entries
    }

    /// What `load` returns, or the error it throws, as a failure.
    private static func result<Value>(_ load: () async throws -> Value) async -> Result<
      Value, Failure
    > {
      do {
        return .success(try await load())
      } catch {
        return .failure(Failure(description: "\(error)"))
      }
    }
  }
#endif
