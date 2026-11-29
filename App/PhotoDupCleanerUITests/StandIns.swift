import XCTest

extension XCUIApplication {
  /// The app on the Stand-ins of ADR 0003, with the Fixture named and an
  /// empty store, with the Access named, such as `denied`, or else the
  /// Fixture's, and with its Scan held after `holdingTheScanAfter` Photos as
  /// `holdTheScan(after:)` holds it. Core reads these arguments in `Launch`.
  @MainActor
  static func onStandIns(
    fixture: String, access: String? = nil, holdingTheScanAfter photos: Int? = nil
  ) -> XCUIApplication {
    let app = XCUIApplication()
    app.launchArguments = ["--stand-ins", fixture, "--empty-store"]
    if let access { app.launchArguments += ["--access", access] }
    if let photos { app.holdTheScan(after: photos) }
    return app
  }

  /// From the next launch on, the Stand-ins hold the Scan once it is done
  /// with the first `photos` Photos (`--hold-after`): it stays running at
  /// "n of m", however slow the runner, until the test cancels it or sends
  /// the app to the background, and the Scans after that stop run at the
  /// Fixture's pace.
  @MainActor
  func holdTheScan(after photos: Int) {
    if let flag = launchArguments.firstIndex(of: "--hold-after") {
      launchArguments.removeSubrange(flag...flag + 1)
    }
    launchArguments += ["--hold-after", "\(photos)"]
  }

  /// Launches the app again on the store it left, as the User does after
  /// iOS terminated it.
  @MainActor
  func launchAgainOnItsStore() {
    launchArguments.removeAll { $0 == "--empty-store" }
    launch()
  }
}
