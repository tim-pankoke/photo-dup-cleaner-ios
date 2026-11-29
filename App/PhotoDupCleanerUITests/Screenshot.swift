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
    guard !XCUIApplication.iOSAlert.exists else {
      XCTFail("No screenshot “\(name)”: iOS shows an alert, which may show the library’s photos")
      return
    }
    let attachment = XCTAttachment(
      screenshot: element?.screenshot() ?? XCUIScreen.main.screenshot())
    attachment.name = name
    attachment.lifetime = .keepAlways
    add(attachment)
  }
}

extension XCUIApplication {
  /// iOS's alert above the app, such as the one that asks for Access to the
  /// photo library, which Springboard shows.
  @MainActor
  static var iOSAlert: XCUIElement {
    XCUIApplication(bundleIdentifier: "com.apple.springboard").alerts.firstMatch
  }
}
