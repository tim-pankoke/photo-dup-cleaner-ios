import XCTest

// What the UI tests find of the colors the screen shows, and how they set the
// device's appearance, light or dark, in which the app draws them: the colors
// of the app's own (spec 0006, Colors), as the spec gives them, and those of
// iOS's that it keeps, as UIKit gives them; and the share of an element's
// pixels that show one.

/// A color as its red, green and blue bytes in sRGB, as #2B5FD0 is (0x2B,
/// 0x5F, 0xD0).
typealias SRGBColor = (red: UInt8, green: UInt8, blue: UInt8)

/// A color the app draws, in light and in dark: one of its own, as spec 0006
/// gives it (Colors), and the app's asset catalog holds it, or one of iOS's
/// that it keeps (Everything else stays iOS's).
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
  /// The yellow of the Celebrations, the sun of the icon: the rays and the
  /// disc of their burst, the same in light and dark.
  static let celebration = AppColor(
    name: "celebration", light: (0xFF, 0xD3, 0x4D), dark: (0xFF, 0xD3, 0x4D))
  /// The checkmark on the disc of a Celebration's burst, on its yellow.
  static let labelOnCelebration = AppColor(
    name: "label on celebration", light: (0x14, 0x13, 0x2B), dark: (0x14, 0x13, 0x2B))

  /// iOS's gray, of the Keep All swipe.
  static let iOSGray = AppColor(name: "iOS's gray", iOS: .systemGray)
  /// iOS's green, of a switch that is on.
  static let iOSGreen = AppColor(name: "iOS's green", iOS: .systemGreen)

  /// The color in the appearance given.
  func `in`(_ appearance: XCUIDevice.Appearance) -> SRGBColor {
    appearance == .dark ? dark : light
  }
}

extension AppColor {
  /// One of iOS's colors, as UIKit gives it in light and in dark, in place
  /// of the values of a spec: so it stays iOS's where iOS changes it.
  init(name: String, iOS color: UIColor) {
    self.init(
      name: name, light: Self.sRGB(of: color, in: .light), dark: Self.sRGB(of: color, in: .dark))
  }

  /// The red, green and blue bytes in sRGB of the color as UIKit resolves it
  /// in the interface style given.
  private static func sRGB(of color: UIColor, in style: UIUserInterfaceStyle) -> SRGBColor {
    var (red, green, blue, alpha): (CGFloat, CGFloat, CGFloat, CGFloat) = (0, 0, 0, 0)
    color.resolvedColor(with: UITraitCollection(userInterfaceStyle: style))
      .getRed(&red, green: &green, blue: &blue, alpha: &alpha)
    func byte(_ component: CGFloat) -> UInt8 { UInt8((min(max(component, 0), 1) * 255).rounded()) }
    return (byte(red), byte(green), byte(blue))
  }
}

extension XCUIDevice.Appearance {
  /// "light" or "dark", as the names of the screenshots end.
  var name: String {
    self == .dark ? "dark" : "light"
  }
}

/// What a screen of the app shows of the device's appearance, by which
/// `inLightAndDark(_:_:)` knows that the app has redrawn it.
enum ScreenAppearance {
  /// The device's appearance, as every screen of the app but the full-screen
  /// view shows.
  case thatOfTheDevice
  /// Dark in either appearance, as the full-screen view is.
  case darkInEither

  /// The appearance the screen shows, once the app has redrawn it, where the
  /// device's is the one given.
  func shown(where device: XCUIDevice.Appearance) -> XCUIDevice.Appearance {
    self == .darkInEither ? .dark : device
  }
}

extension XCTestCase {
  /// Sets the device's appearance to light, and then to dark, as the User
  /// does in Control Center, and runs `body` in each, which checks what the
  /// screen shows and keeps its screenshots (`screenshot(_:in:)`), once the
  /// app has redrawn the screen in it: once it shows the appearance the
  /// screen given shows then (`screenShows(_:)`), and fails where it does not
  /// (`setAppearance(_:on:)`). Then it sets the appearance back to light, the
  /// simulator's own, in which every other UI test runs: after a failure too,
  /// as the test ends.
  @MainActor
  func inLightAndDark(
    _ screen: ScreenAppearance = .thatOfTheDevice, file: StaticString = #filePath,
    line: UInt = #line, _ body: (XCUIDevice.Appearance) -> Void
  ) {
    addTeardownBlock { @MainActor in XCUIDevice.shared.appearance = .light }
    for appearance in [XCUIDevice.Appearance.light, .dark] {
      let shown = screen.shown(where: appearance)
      XCTAssertTrue(
        setAppearance(appearance, on: screen),
        "the screen does not show \(shown.name) with the device in \(appearance.name)",
        file: file, line: line)
      body(appearance)
    }
    XCUIDevice.shared.appearance = .light
  }

  /// Sets the device's appearance to the one given, and waits until the
  /// screen given shows what it shows then, for ten seconds at most: true
  /// where it does. Where it does not, it sets the other appearance, waits
  /// as long until the screen shows that, and sets the one given again,
  /// before it waits once more. A simulator under load, as a clone of a full
  /// make e2e beside another run is, now and then drops a change of
  /// appearance, such as the return to light after a screenshot in dark, and
  /// keeps the other appearance, for the app it launches next too, while it
  /// takes each later set to the appearance it believes it has as no change.
  @MainActor
  private func setAppearance(
    _ appearance: XCUIDevice.Appearance, on screen: ScreenAppearance
  ) -> Bool {
    XCUIDevice.shared.appearance = appearance
    if waitUntilTheScreenShows(screen.shown(where: appearance)) { return true }
    let other: XCUIDevice.Appearance = appearance == .dark ? .light : .dark
    XCUIDevice.shared.appearance = other
    _ = waitUntilTheScreenShows(screen.shown(where: other))
    XCUIDevice.shared.appearance = appearance
    return waitUntilTheScreenShows(screen.shown(where: appearance))
  }

  /// Waits until the screen shows the appearance given (`screenShows(_:)`),
  /// for ten seconds at most: true where it does.
  @MainActor
  private func waitUntilTheScreenShows(_ appearance: XCUIDevice.Appearance) -> Bool {
    let redrawn = XCTNSPredicateExpectation(
      predicate: NSPredicate { _, _ in self.screenShows(appearance) }, object: nil)
    return XCTWaiter.wait(for: [redrawn], timeout: 10) == .completed
  }

  /// Whether the screen shows the appearance given, as the app draws it, by
  /// its backgrounds: most of its pixels are light in light, with their red,
  /// green and blue bytes 128 or more on average, and dark in dark. Its
  /// texts, controls and Photos take far less of it: a quarter at most, or a
  /// third in the full-screen view, whose Photo lies on black in either
  /// appearance.
  @MainActor
  private func screenShows(_ appearance: XCUIDevice.Appearance) -> Bool {
    guard let pixels = try? pixels(of: XCUIScreen.main.screenshot(), downscaledBy: 4),
      !pixels.isEmpty
    else { return false }
    let light = pixels.count { (Int($0.red) + Int($0.green) + Int($0.blue)) / 3 >= 128 }
    return (2 * light > pixels.count) == (appearance == .light)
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
    try pixels(of: element.screenshot()).count { pixel in matches(pixel, color) }
  }

  /// The share of the pixels the element shows, from 0 to 1, in the sRGB
  /// color given, or one that looks the same.
  @MainActor
  func shareOfPixels(of color: SRGBColor, in element: XCUIElement) throws -> Double {
    let pixels = try pixels(of: element.screenshot())
    guard !pixels.isEmpty else { return 0 }
    return Double(pixels.count { matches($0, color) }) / Double(pixels.count)
  }

  /// The pixels of the screenshot, each as its red, green and blue bytes in
  /// sRGB, at its size, or that many times smaller in width and in height,
  /// for a share of a whole screen that need not count every pixel.
  @MainActor
  private func pixels(
    of screenshot: XCUIScreenshot, downscaledBy factor: Int = 1
  ) throws -> [SRGBColor] {
    let image = try XCTUnwrap(screenshot.image.cgImage)
    let (width, height) = (max(1, image.width / factor), max(1, image.height / factor))
    let sRGB = try XCTUnwrap(CGColorSpace(name: CGColorSpace.sRGB))
    var bytes = [UInt8](repeating: 0, count: 4 * width * height)
    try bytes.withUnsafeMutableBytes { buffer in
      let context = CGContext(
        data: buffer.baseAddress, width: width, height: height, bitsPerComponent: 8,
        bytesPerRow: 4 * width, space: sRGB, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)
      try XCTUnwrap(context).draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
    }
    return stride(from: 0, to: bytes.count, by: 4).map { (bytes[$0], bytes[$0 + 1], bytes[$0 + 2]) }
  }

  /// Whether the two colors look the same: each byte apart by 12 at most.
  private func matches(_ pixel: SRGBColor, _ color: SRGBColor) -> Bool {
    abs(Int(pixel.red) - Int(color.red)) <= 12 && abs(Int(pixel.green) - Int(color.green)) <= 12
      && abs(Int(pixel.blue) - Int(color.blue)) <= 12
  }
}
