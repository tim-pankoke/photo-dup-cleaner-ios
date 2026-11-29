import Accelerate
import CoreGraphics

extension Analysis.Findings {
  /// The sharpness of a thumbnail, as every analyzer finds it: the variance
  /// of the 4-neighbour Laplacian of the thumbnail in shades of gray from 0 to
  /// 1, at its own size, computed with Accelerate. It is taken over the inner
  /// pixels, since the convolution leaves the outer ones at 0. A thumbnail
  /// without inner pixels, 2 pixels wide or high or less, has a sharpness of
  /// 0.
  static func sharpness(of thumbnail: CGImage) -> Float {
    let width = thumbnail.width
    let height = thumbnail.height
    guard width > 2, height > 2 else { return 0 }
    let levels = Bitmap.bytes(
      of: thumbnail, width: width, height: height, colorSpace: CGColorSpaceCreateDeviceGray())
    let laplacian = vDSP.convolve(
      shadesOfGray(levels), rowCount: height, columnCount: width,
      with3x3Kernel: [0, 1, 0, 1, -4, 1, 0, 1, 0])
    var inner: [Float] = []
    inner.reserveCapacity((width - 2) * (height - 2))
    for row in 1..<(height - 1) {
      inner.append(contentsOf: laplacian[(row * width + 1)..<(row * width + width - 1)])
    }
    return vDSP.meanSquare(vDSP.add(-vDSP.mean(inner), inner))
  }
}

/// 8-bit gray levels as shades of gray from 0 to 1.
func shadesOfGray(_ levels: [UInt8]) -> [Float] {
  vDSP.divide(vDSP.integerToFloatingPoint(levels, floatingPointType: Float.self), 255)
}
