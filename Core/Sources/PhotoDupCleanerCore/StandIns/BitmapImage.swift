#if DEBUG
  import CoreGraphics

  extension Bitmap {
    /// An image of the size given, of what `draw` draws, for the Stand-ins'
    /// generated images and for their tests.
    public static func image(
      width: Int, height: Int, colorSpace: CGColorSpace = CGColorSpaceCreateDeviceRGB(),
      draw: (CGContext) -> Void
    ) -> CGImage {
      let context = context(width: width, height: height, colorSpace: colorSpace, data: nil)
      draw(context)
      guard let image = context.makeImage() else {
        preconditionFailure("No image from a bitmap context")
      }
      return image
    }
  }
#endif
