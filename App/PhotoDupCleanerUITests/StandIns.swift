import XCTest

extension XCUIApplication {
  /// The app on the Stand-ins of ADR 0003, with the Fixture named and an
  /// empty store. Core reads these arguments in `LibraryModel.launching`.
  @MainActor
  static func onStandIns(fixture: String) -> XCUIApplication {
    let app = XCUIApplication()
    app.launchArguments = ["--stand-ins", fixture, "--empty-store"]
    return app
  }

  /// Launches the app again on the store it left, as the User does after
  /// iOS terminated it.
  @MainActor
  func launchAgainOnItsStore() {
    launchArguments.removeAll { $0 == "--empty-store" }
    launch()
  }
}
