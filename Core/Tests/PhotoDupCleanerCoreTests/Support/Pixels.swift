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
#endif
