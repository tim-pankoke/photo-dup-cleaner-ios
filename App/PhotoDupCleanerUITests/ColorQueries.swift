import XCTest

// What the UI tests find of the colors the screen shows, and how they set the
// device's appearance, light or dark, in which the app draws them: the colors
// of the app's own (spec 0006, Colors), as the spec gives them, and the share
// of an element's pixels that show one.

/// A color as its red, green and blue bytes in sRGB, as #2B5FD0 is (0x2B,
/// 0x5F, 0xD0).
typealias SRGBColor = (red: UInt8, green: UInt8, blue: UInt8)

/// A color of the app's own, in light and in dark, as spec 0006 gives it
/// (Colors), and the app's asset catalog holds it.
struct AppColor {
  let name: String
  let light: SRGBColor
  let dark: SRGBColor

  /// The app's accent color: its buttons, links, the Done swipe and the
  /// Scan's progress bar.
  static let accent = AppColor(name: "accent", light: (0x2B, 0x5F, 0xD0), dark: (0x6A, 0xA6, 0xFF))
  /// The filled circle of the Keep mark of a Keeper.
  static let keep = AppColor(name: "keep", light: (0x15, 0x73, 0x39), dark: (0x3D, 0xDC, 0x84))
  /// Every destructive control the app draws.
  static let danger = AppColor(name: "danger", light: (0xC9, 0x28, 0x1C), dark: (0xFF, 0x6B, 0x5E))
  /// "Changed since your choice".
  static let notice = AppColor(name: "notice", light: (0x9A, 0x52, 0x00), dark: (0xFF, 0xB3, 0x40))
  /// The label of a button filled with the accent, and the Done swipe's.
  static let labelOnAccent = AppColor(
    name: "label on accent", light: (0xFF, 0xFF, 0xFF), dark: (0x0B, 0x15, 0x30))
  /// The checkmark of the Keep mark of a Keeper, on keep.
  static let labelOnKeep = AppColor(
    name: "label on keep", light: (0xFF, 0xFF, 0xFF), dark: (0x06, 0x2A, 0x14))
  /// The label of the Delete button, filled with danger.
  static let labelOnDanger = AppColor(
    name: "label on danger", light: (0xFF, 0xFF, 0xFF), dark: (0x2A, 0x08, 0x05))

  /// The color in the appearance given.
  func `in`(_ appearance: XCUIDevice.Appearance) -> SRGBColor {
    appearance == .dark ? dark : light
  }
}

extension XCUIDevice.Appearance {
  /// "light" or "dark", as the names of the screenshots end.
  var name: String {
    self == .dark ? "dark" : "light"
  }
}

extension XCTestCase {
  /// Sets the device's appearance to light, and then to dark, as the User
  /// does in Control Center, and runs `body` in each, which checks what the
  /// screen shows and keeps its screenshots (`screenshot(_:in:)`): the app
  /// redraws itself in a moment, which `body` gives it by waiting for a color
  /// to show (`assertShows(_:in:on:atLeast:)`), and the second it waits here
  /// gives it otherwise. Then it sets the appearance back to light, the
  /// simulator's own, in which every other UI test runs: after a failure too,
  /// as the test ends.
  @MainActor
  func inLightAndDark(_ body: (XCUIDevice.Appearance) -> Void) {
    addTeardownBlock { @MainActor in XCUIDevice.shared.appearance = .light }
    for appearance in [XCUIDevice.Appearance.light, .dark] {
      XCUIDevice.shared.appearance = appearance
      _ = XCTWaiter.wait(for: [XCTestExpectation(description: "the app redraws")], timeout: 1)
      body(appearance)
    }
    XCUIDevice.shared.appearance = .light
  }

  /// Keeps a screenshot of the screen as `screenshot(_:)` does, under the
  /// name given and the appearance it shows, such as "…-in-dark".
  @MainActor
  func screenshot(_ name: String, in appearance: XCUIDevice.Appearance) {
    screenshot("\(name)-in-\(appearance.name)")
  }

  /// Waits until at least that share of the pixels the element shows, from 0
  /// to 1, are of the app's color given in the appearance given, or look the
  /// same, as once the app has redrawn itself in it, and fails where they do
  /// not within ten seconds.
  @MainActor
  func assertShows(
    _ color: AppColor, in appearance: XCUIDevice.Appearance, on element: XCUIElement,
    atLeast share: Double, file: StaticString = #filePath, line: UInt = #line
  ) {
    XCTAssertTrue(element.waitForExistence(timeout: 10), file: file, line: line)
    let wanted = color.in(appearance)
    var shown = 0.0
    let drawn = XCTNSPredicateExpectation(
      predicate: NSPredicate { _, _ in
        shown = (try? self.shareOfPixels(of: wanted, in: element)) ?? 0
        return shown >= share
      }, object: nil)
    XCTAssertEqual(
      XCTWaiter.wait(for: [drawn], timeout: 10), .completed,
      "\(element.label) shows \(color.name) in \(appearance.name) in \(shown) of its pixels, not \(share)",
      file: file, line: line)
  }

  /// How many pixels the element shows in the sRGB color given, or one that
  /// looks the same.
  @MainActor
  func pixelCount(of color: SRGBColor, in element: XCUIElement) throws -> Int {
    try pixels(of: element).count { pixel in matches(pixel, color) }
  }

  /// The share of the pixels the element shows, from 0 to 1, in the sRGB
  /// color given, or one that looks the same.
  @MainActor
  func shareOfPixels(of color: SRGBColor, in element: XCUIElement) throws -> Double {
    let pixels = try pixels(of: element)
    guard !pixels.isEmpty else { return 0 }
    return Double(pixels.count { matches($0, color) }) / Double(pixels.count)
  }

  /// The pixels of a screenshot of the element, each as its red, green and
  /// blue bytes in sRGB.
  @MainActor
  private func pixels(of element: XCUIElement) throws -> [SRGBColor] {
    let image = try XCTUnwrap(element.screenshot().image.cgImage)
    let sRGB = try XCTUnwrap(CGColorSpace(name: CGColorSpace.sRGB))
    var bytes = [UInt8](repeating: 0, count: 4 * image.width * image.height)
    try bytes.withUnsafeMutableBytes { buffer in
      let context = CGContext(
        data: buffer.baseAddress, width: image.width, height: image.height, bitsPerComponent: 8,
        bytesPerRow: 4 * image.width, space: sRGB,
        bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)
      try XCTUnwrap(context)
        .draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
    }
    return stride(from: 0, to: bytes.count, by: 4).map { (bytes[$0], bytes[$0 + 1], bytes[$0 + 2]) }
  }

  /// Whether the two colors look the same: each byte apart by 12 at most.
  private func matches(_ pixel: SRGBColor, _ color: SRGBColor) -> Bool {
    abs(Int(pixel.red) - Int(color.red)) <= 12 && abs(Int(pixel.green) - Int(color.green)) <= 12
      && abs(Int(pixel.blue) - Int(color.blue)) <= 12
  }
}
