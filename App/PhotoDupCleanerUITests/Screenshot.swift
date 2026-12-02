import XCTest

extension XCTestCase {
  /// Keeps a screenshot of the screen in the test's result, under the name
  /// given: of the whole screen, or of only the part the element given
  /// covers, where the rest may show photos of the simulator's library.
  /// `make e2e` exports each one as `artifacts/e2e/<name>.png`, so the name is
  /// unique among the UI tests and starts with a number that orders it.
  ///
  /// It keeps none while iOS shows an alert, and fails the test instead: the
  /// one that asks for Access shows photos of the simulator's library, and
  /// an alert left unanswered outlives the app, into later tests and runs
  /// (`RealLibraryTests`).
  @MainActor
  func screenshot(_ name: String, of element: XCUIElement? = nil) {
    keep(name) {
      XCTAttachment(screenshot: element?.screenshot() ?? XCUIScreen.main.screenshot())
    }
  }

  /// Keeps a screenshot of the element given, as `screenshot(_:of:)` does,
  /// without that many points at its left and right edges, where its
  /// neighbors reach into it.
  @MainActor
  func screenshot(_ name: String, of element: XCUIElement, withoutItsSides margin: CGFloat) {
    keep(name) {
      XCTAttachment(image: element.screenshot().image.withoutItsSides(margin))
    }
  }

  /// Takes the screenshot and keeps it under the name given, unless iOS shows
  /// an alert.
  @MainActor
  private func keep(_ name: String, _ takeScreenshot: () -> XCTAttachment) {
    guard !XCUIApplication.iOSAlert.exists else {
      XCTFail("No screenshot “\(name)”: iOS shows an alert, which may show the library’s photos")
      return
    }
    let attachment = takeScreenshot()
    attachment.name = name
    attachment.lifetime = .keepAlways
    add(attachment)
  }
}

extension UIImage {
  /// The image without that many points at its left and right edges.
  fileprivate func withoutItsSides(_ margin: CGFloat) -> UIImage {
    let rest = CGSize(width: size.width - 2 * margin, height: size.height)
    return UIGraphicsImageRenderer(size: rest, format: imageRendererFormat).image { _ in
      draw(at: CGPoint(x: -margin, y: 0))
    }
  }
}

extension XCUIApplication {
  /// Springboard, which shows the Home Screen, and iOS's alerts above the app.
  @MainActor
  static var springboard: XCUIApplication {
    XCUIApplication(bundleIdentifier: "com.apple.springboard")
  }

  /// iOS's alert above the app, such as the one that asks for Access to the
  /// photo library.
  @MainActor
  static var iOSAlert: XCUIElement {
    springboard.alerts.firstMatch
  }
}
