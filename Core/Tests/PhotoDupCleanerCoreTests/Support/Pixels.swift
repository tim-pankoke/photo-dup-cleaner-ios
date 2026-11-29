#if DEBUG
  import CoreGraphics
  import PhotoDupCleanerCore

  /// The image's pixels as RGB bytes, four to a pixel, row by row, so that
  /// tests can compare two images.
  func pixels(of image: CGImage) -> [UInt8] {
    Bitmap.bytes(
      of: image, width: image.width, height: image.height,
      colorSpace: CGColorSpaceCreateDeviceRGB())
  }

  /// The size of a generated Photo whose Original a test loads: larger than
  /// its thumbnail of 512 × 384, and small enough to draw fast.
  let originalSize = PixelSize(width: 640, height: 480)
#endif
