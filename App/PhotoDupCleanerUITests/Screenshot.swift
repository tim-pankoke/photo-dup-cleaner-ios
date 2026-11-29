import XCTest

extension XCTestCase {
  /// Keeps a screenshot of the screen in the test's result, under the name
  /// given. `make e2e` exports each one as `artifacts/e2e/<name>.png`, so the
  /// name is unique among the UI tests and starts with a number that orders it.
  ///
  /// It keeps none while iOS shows an alert, and fails the test instead: the
  /// one that asks for Access shows photos of the simulator's library, and
  /// an alert left unanswered outlives the app, into later tests and runs
  /// (`RealLibraryTests`).
  @MainActor
  func screenshot(_ name: String) {
    guard !XCUIApplication.springboard.alerts.firstMatch.exists else {
      XCTFail("No screenshot “\(name)”: iOS shows an alert, which may show the library’s photos")
      return
    }
    let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
    attachment.name = name
    attachment.lifetime = .keepAlways
    add(attachment)
  }
}

extension XCUIApplication {
  /// Springboard, which shows iOS's alerts, such as the one that asks for
  /// Access to the photo library.
  @MainActor
  static var springboard: XCUIApplication {
    XCUIApplication(bundleIdentifier: "com.apple.springboard")
  }
}
