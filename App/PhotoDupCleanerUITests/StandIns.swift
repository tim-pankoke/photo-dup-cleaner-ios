import XCTest

extension XCUIApplication {
  /// The app on the Stand-ins of ADR 0003, with the Fixture named and an
  /// empty store, and with the Access named, such as `denied`, or else the
  /// Fixture's. Core reads these arguments in `LibraryModel.launching`.
  @MainActor
  static func onStandIns(fixture: String, access: String? = nil) -> XCUIApplication {
    let app = XCUIApplication()
    app.launchArguments = ["--stand-ins", fixture, "--empty-store"]
    if let access { app.launchArguments += ["--access", access] }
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
