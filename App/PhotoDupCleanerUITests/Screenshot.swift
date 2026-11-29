import XCTest

extension XCTestCase {
  /// Keeps a screenshot of the screen in the test's result, under the name
  /// given. `make e2e` exports each one as `artifacts/e2e/<name>.png`, so the
  /// name is unique among the UI tests and starts with a number that orders it.
  @MainActor
  func screenshot(_ name: String) {
    let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
    attachment.name = name
    attachment.lifetime = .keepAlways
    add(attachment)
  }
}
