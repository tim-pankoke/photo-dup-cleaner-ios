import CoreGraphics

/// A bitmap of 8 bits a component, which images are drawn into smoothly
/// scaled, for the sharpness of a thumbnail and for the Stand-in analyzer: in a
/// gray color space one byte a pixel, in an RGB one four, the last of them
/// unused. Debug builds also draw images with it, for the Stand-ins and their
/// tests (`Bitmap.image(width:height:colorSpace:draw:)`).
public enum Bitmap {
  /// The image drawn at the size given, as its bytes row by row.
  public static func bytes(
    of image: CGImage, width: Int, height: Int, colorSpace: CGColorSpace
  ) -> [UInt8] {
    var bytes = [UInt8](
      repeating: 0, count: width * height * bytesPerPixel(colorSpace))
    bytes.withUnsafeMutableBytes { buffer in
      context(width: width, height: height, colorSpace: colorSpace, data: buffer.baseAddress)
        .draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
    }
    return bytes
  }

  private static func bytesPerPixel(_ colorSpace: CGColorSpace) -> Int {
    colorSpace.numberOfComponents == 1 ? 1 : 4
  }

  /// A context that draws into `data`, or into memory of its own where it
  /// is nil.
  static func context(
    width: Int, height: Int, colorSpace: CGColorSpace, data: UnsafeMutableRawPointer?
  ) -> CGContext {
    let alpha: CGImageAlphaInfo = bytesPerPixel(colorSpace) == 1 ? .none : .noneSkipLast
    guard
      let context = CGContext(
        data: data, width: width, height: height, bitsPerComponent: 8,
        bytesPerRow: data == nil ? 0 : width * bytesPerPixel(colorSpace), space: colorSpace,
        bitmapInfo: alpha.rawValue)
    else { preconditionFailure("No bitmap context of \(width) × \(height)") }
    context.interpolationQuality = .high
    return context
  }
}
