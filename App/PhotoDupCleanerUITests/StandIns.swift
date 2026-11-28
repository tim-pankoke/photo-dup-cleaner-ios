import XCTest

extension XCUIApplication {
  /// The app on the stand-ins of ADR 0003, with the fixture named and an
  /// empty store. Core reads these arguments in `LibraryModel.launching`.
  @MainActor
  static func onStandIns(fixture: String) -> XCUIApplication {
    let app = XCUIApplication()
    app.launchArguments = ["--stand-ins", fixture, "--empty-store"]
    return app
  }
}
