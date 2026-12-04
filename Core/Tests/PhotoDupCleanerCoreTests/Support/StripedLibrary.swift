import CoreGraphics
import Foundation
import PhotoDupCleanerCore

/// A photo library for the tests that a release build runs, which holds no
/// Stand-in (`ReleaseBuildTests.swift`): `count` Photos under full Access, each
/// taken an hour after the one before and identified as `photo-1` and so on,
/// which all show the same stripes, drawn in code. Each thumbnail comes from
/// the iPhone.
struct StripedLibrary: PhotoLibrary {
  private let held: [Photo]

  init(_ count: Int) {
    let first = Date(timeIntervalSince1970: 1_780_308_000)
    held = (0..<count).map { index in
      let created = first + Double(index) * 3_600
      return Photo(
        id: "photo-\(index + 1)", creationDate: created, modificationDate: created,
        pixelSize: PixelSize(width: 640, height: 480))
    }
  }

  var access: LibraryAccess { .full }

  func requestFullAccess() async -> LibraryAccess {
    access
  }

  func photos() async -> [Photo] {
    held
  }

  func thumbnail(of photo: Photo) async throws -> Thumbnail {
    Thumbnail(image: Self.stripes(photo.pixelSize.thumbnailSize), fetchedFromICloud: false)
  }

  func original(of photo: Photo) async throws -> CGImage {
    Self.stripes(photo.pixelSize)
  }

  func photos(identifiedBy photoIDs: Set<Photo.ID>) async -> [Photo] {
    held.filter { photoIDs.contains($0.id) }
  }

  /// It knows no size, as PhotoKit before iOS 27.
  func sizes(of photoIDs: Set<Photo.ID>) async -> [Photo.ID: Int] {
    [:]
  }

  /// It deletes nothing: the tests of release builds delete nothing.
  func delete(_ photoIDs: Set<Photo.ID>) async -> DeletionAnswer {
    .failed(reason: "The striped library deletes nothing.")
  }

  /// Red and blue stripes across, eight of them, at the size given. They are
  /// drawn here, since `Drawing` and the Bitmap that draws it exist in debug
  /// builds only.
  private static func stripes(_ size: PixelSize) -> CGImage {
    guard
      let context = CGContext(
        data: nil, width: size.width, height: size.height, bitsPerComponent: 8, bytesPerRow: 0,
        space: CGColorSpaceCreateDeviceRGB(),
        bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)
    else { preconditionFailure("No bitmap context of \(size.width) × \(size.height)") }
    let height = CGFloat(size.height) / 8
    for stripe in 0..<8 {
      context.setFillColor(
        stripe.isMultiple(of: 2)
          ? CGColor(red: 0.9, green: 0.2, blue: 0.1, alpha: 1)
          : CGColor(red: 0.1, green: 0.2, blue: 0.8, alpha: 1))
      context.fill(
        CGRect(x: 0, y: CGFloat(stripe) * height, width: CGFloat(size.width), height: height))
    }
    guard let image = context.makeImage() else {
      preconditionFailure("No image of \(size.width) × \(size.height)")
    }
    return image
  }
}
