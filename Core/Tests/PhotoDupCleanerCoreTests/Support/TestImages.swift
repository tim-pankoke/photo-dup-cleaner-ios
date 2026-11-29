#if DEBUG
  import CoreGraphics
  import Foundation
  import ImageIO
  import PhotoDupCleanerCore
  import UniformTypeIdentifiers

  /// A grayscale image of the gray levels given, row by row from the top.
  func grayImage(width: Int, height: Int, levels: [UInt8]) -> CGImage {
    precondition(levels.count == width * height)
    guard let provider = CGDataProvider(data: Data(levels) as CFData),
      let image = CGImage(
        width: width, height: height, bitsPerComponent: 8, bitsPerPixel: 8, bytesPerRow: width,
        space: CGColorSpaceCreateDeviceGray(),
        bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.none.rawValue),
        provider: provider, decode: nil, shouldInterpolate: false, intent: .defaultIntent)
    else { preconditionFailure("No grayscale image of \(width) × \(height)") }
    return image
  }

  /// The image drawn again at another size, smoothly scaled.
  func resized(
    _ image: CGImage, width: Int, height: Int,
    colorSpace: CGColorSpace = CGColorSpaceCreateDeviceRGB()
  ) -> CGImage {
    Bitmap.image(width: width, height: height, colorSpace: colorSpace) { context in
      context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
    }
  }

  /// The image's thumbnail, as the photo library hands it to a Scan: fitted
  /// into 512 × 512 and never larger than the image.
  func thumbnail(of image: CGImage) -> CGImage {
    let size = InMemoryPhotoLibrary.thumbnailSize(
      of: PixelSize(width: image.width, height: image.height))
    return resized(image, width: size.width, height: size.height)
  }

  /// A blurred copy of the image: drawn at an eighth of its size, then scaled
  /// back up.
  func blurred(_ image: CGImage) -> CGImage {
    resized(
      resized(image, width: max(1, image.width / 8), height: max(1, image.height / 8)),
      width: image.width, height: image.height)
  }

  /// The image in shades of gray.
  func grayscale(_ image: CGImage) -> CGImage {
    resized(
      image, width: image.width, height: image.height, colorSpace: CGColorSpaceCreateDeviceGray())
  }

  /// The image saved as a JPEG at the quality given, from 0 to 1, and read
  /// back, as a copy saved again from a messenger would be.
  func jpegCopy(_ image: CGImage, quality: Double) -> CGImage {
    let data = NSMutableData()
    guard
      let destination = CGImageDestinationCreateWithData(
        data, UTType.jpeg.identifier as CFString, 1, nil)
    else { preconditionFailure("No JPEG destination") }
    CGImageDestinationAddImage(
      destination, image,
      [kCGImageDestinationLossyCompressionQuality: quality] as CFDictionary)
    guard CGImageDestinationFinalize(destination),
      let source = CGImageSourceCreateWithData(data, nil),
      let copy = CGImageSourceCreateImageAtIndex(source, 0, nil)
    else { preconditionFailure("No JPEG copy of \(image.width) × \(image.height)") }
    return copy
  }
#endif
