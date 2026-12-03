#if DEBUG
  import CoreGraphics
  import CoreText
  import Foundation
  import PhotoDupCleanerCore

  /// Images of different kinds, drawn in code, never taken from a real photo
  /// (CLAUDE.md, Data and secrets), for the tests of the Vision analyzer.
  /// Vision sees two `GeneratedImage`s as close together, from 0.16 apart,
  /// under the default similarity threshold of 0.18, since each is shapes on
  /// a gradient; these it sees as different
  /// (`docs/research/vision-photokit-swiftdata-in-tests.md`).
  /// Each is drawn in proportion to the size it is rendered at.
  enum Drawing: CaseIterable, Sendable {
    /// Red and blue stripes across.
    case stripes
    /// A black and white checkerboard.
    case checkerboard
    /// Green rings around the middle, on yellow.
    case rings
    /// A blue sky with a sun, over green ground.
    case landscape
    /// Lines of black text on white, as a document is.
    case page
    /// The shapes on a gradient of `GeneratedImage`.
    case shapes

    func render(_ size: PixelSize) -> CGImage {
      let width = CGFloat(size.width)
      let height = CGFloat(size.height)
      return Bitmap.image(width: size.width, height: size.height) { context in
        switch self {
        case .stripes:
          for stripe in 0..<12 {
            context.setFillColor(
              stripe.isMultiple(of: 2)
                ? CGColor(red: 0.9, green: 0.2, blue: 0.1, alpha: 1)
                : CGColor(red: 0.1, green: 0.2, blue: 0.8, alpha: 1))
            context.fill(
              CGRect(
                x: 0, y: CGFloat(stripe) * height / 12, width: width, height: height / 12))
          }
        case .checkerboard:
          for column in 0..<16 {
            for row in 0..<12 {
              context.setFillColor(
                CGColor(gray: (column + row).isMultiple(of: 2) ? 0 : 1, alpha: 1))
              context.fill(
                CGRect(
                  x: CGFloat(column) * width / 16, y: CGFloat(row) * height / 12,
                  width: width / 16, height: height / 12))
            }
          }
        case .rings:
          context.setFillColor(CGColor(red: 0.95, green: 0.9, blue: 0.6, alpha: 1))
          context.fill(CGRect(x: 0, y: 0, width: width, height: height))
          context.setStrokeColor(CGColor(red: 0.2, green: 0.5, blue: 0.2, alpha: 1))
          context.setLineWidth(width / 60)
          for radius in stride(from: width / 30, to: width, by: width / 20) {
            context.strokeEllipse(
              in: CGRect(
                x: width / 2 - radius, y: height / 2 - radius, width: 2 * radius,
                height: 2 * radius))
          }
        case .landscape:
          context.setFillColor(CGColor(red: 0.5, green: 0.7, blue: 1, alpha: 1))
          context.fill(CGRect(x: 0, y: height / 2, width: width, height: height / 2))
          context.setFillColor(CGColor(red: 0.2, green: 0.6, blue: 0.2, alpha: 1))
          context.fill(CGRect(x: 0, y: 0, width: width, height: height / 2))
          context.setFillColor(CGColor(red: 1, green: 0.9, blue: 0.2, alpha: 1))
          context.fillEllipse(
            in: CGRect(x: width * 0.7, y: height * 0.7, width: width / 10, height: width / 10))
        case .page:
          context.setFillColor(CGColor(gray: 1, alpha: 1))
          context.fill(CGRect(x: 0, y: 0, width: width, height: height))
          let attributes: [NSAttributedString.Key: Any] = [
            NSAttributedString.Key(kCTFontAttributeName as String): CTFontCreateWithName(
              "Helvetica" as CFString, height / 14, nil),
            NSAttributedString.Key(kCTForegroundColorAttributeName as String): CGColor(
              gray: 0, alpha: 1),
          ]
          for line in 0..<12 {
            let text = NSAttributedString(
              string: "Lorem ipsum dolor sit amet, consectetur \(line + 1)",
              attributes: attributes)
            context.textPosition = CGPoint(
              x: width / 20, y: height - CGFloat(line + 1) * height / 13)
            CTLineDraw(CTLineCreateWithAttributedString(text), context)
          }
        case .shapes:
          context.draw(
            GeneratedImage(seed: 1).render(size),
            in: CGRect(x: 0, y: 0, width: width, height: height))
        }
      }
    }
  }
#endif
