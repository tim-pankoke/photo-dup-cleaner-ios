import CoreGraphics
import Foundation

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
)
  -> CGImage
{
  let alpha = colorSpace.numberOfComponents == 1 ? CGImageAlphaInfo.none : .noneSkipLast
  guard
    let context = CGContext(
      data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
      space: colorSpace,
      bitmapInfo: alpha.rawValue)
  else { preconditionFailure("No bitmap context of \(width) × \(height)") }
  context.interpolationQuality = .high
  context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
  guard let result = context.makeImage() else {
    preconditionFailure("No image from a bitmap context")
  }
  return result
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
