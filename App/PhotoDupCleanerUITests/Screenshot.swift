import XCTest

extension XCTestCase {
  /// Keeps a screenshot of the screen in the test's result, under the name
  /// given. `make e2e` exports each one as `artifacts/e2e/<name>.png`, so the
  /// name is unique among the UI tests and starts with a number that orders it.
  @MainActor
  func screenshot(_ name: String) {
    keep(XCUIScreen.main.screenshot(), as: name)
  }

  /// Keeps a screenshot of the element given alone, as `screenshot(_:)`
  /// keeps one of the screen, where the rest of the screen holds what the
  /// tests did not seed, such as the Apple Account at the root of Settings
  /// (CLAUDE.md, Data and secrets).
  @MainActor
  func screenshot(_ name: String, of element: XCUIElement) {
    keep(element.screenshot(), as: name)
  }

  @MainActor
  private func keep(_ screenshot: XCUIScreenshot, as name: String) {
    let attachment = XCTAttachment(screenshot: screenshot)
    attachment.name = name
    attachment.lifetime = .keepAlways
    add(attachment)
  }
}
