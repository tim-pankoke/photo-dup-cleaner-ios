import XCTest

extension XCUIApplication {
  /// The purpose string of the app's Info.plist, which iOS's alert for Access
  /// shows, and so does the Stand-ins'.
  static let purposeString =
    "Photo Cleaner looks through the photos on this iPhone to find similar ones. "
    + "They never leave your device."

  /// The app as every UI test launches it: with its log kept off its
  /// standard error. Xcode has the app copy its log there
  /// (`OS_ACTIVITY_DT_MODE`), which xcodebuild reads into the result bundle,
  /// and XCTest evaluates each query inside the app, logging every attribute
  /// it reads. So each query waited on xcodebuild's reading: where a busy CI
  /// runner read slowly for minutes, a query failed with "Timed out while
  /// evaluating UI query". The log stays in the simulator's unified log.
  @MainActor
  static func withItsLogOffStandardError() -> XCUIApplication {
    let app = XCUIApplication()
    app.launchEnvironment["OS_ACTIVITY_DT_MODE"] = "NO"
    return app
  }

  /// The app on the Stand-ins of ADR 0003, with the Fixture named and an
  /// empty store, with the Access named, such as `denied`, or else the
  /// Fixture's, with its Scan held after `holdingTheScanAfter` Photos as
  /// `holdTheScan(after:)` holds it, and with the answer named to the
  /// continued task of a Scan the User starts with a tap: `runs`, so that
  /// the Scan goes on as the app leaves the foreground, or `refuses`, as
  /// without the answer, as the simulator refuses every task. Core reads
  /// these arguments in `Launch`.
  @MainActor
  static func onStandIns(
    fixture: String, access: String? = nil, holdingTheScanAfter photos: Int? = nil,
    continuedTask answer: String? = nil
  ) -> XCUIApplication {
    let app = withItsLogOffStandardError()
    app.launchArguments = ["--stand-ins", fixture, "--empty-store"]
    if let access { app.setLaunchArgument("--access", to: access) }
    if let photos { app.holdTheScan(after: photos) }
    if let answer { app.setLaunchArgument("--continued-task", to: answer) }
    return app
  }

  /// From the next launch on, the app has the launch argument given, with
  /// the value given in place of any it had.
  @MainActor
  func setLaunchArgument(_ flag: String, to value: String) {
    if let index = launchArguments.firstIndex(of: flag) {
      launchArguments.removeSubrange(index...index + 1)
    }
    launchArguments += [flag, value]
  }

  /// From the next launch on, the Stand-ins hold the Scan once it is done
  /// with the first `photos` Photos (`--hold-after`): it stays running at
  /// "n of m", however slow the runner, until the test cancels it or sends
  /// the app to the background, and the Scans after that, and one that goes
  /// on in the background, run at the Fixture's pace. A Check at launch that
  /// comes to a later Photo is held so too, until the app leaves the
  /// foreground.
  @MainActor
  func holdTheScan(after photos: Int) {
    setLaunchArgument("--hold-after", to: "\(photos)")
  }

  /// From the next launch on, the app's screens move as under iOS's Reduce
  /// Motion (`--reduce-motion`), which XCTest cannot turn on in the
  /// simulator's settings.
  @MainActor
  func reduceMotion() {
    if !launchArguments.contains("--reduce-motion") {
      launchArguments.append("--reduce-motion")
    }
  }

  /// From the next launch on, the Stand-ins take that many seconds each time
  /// they hand out their Photos (`--reading-pace`), so that the library
  /// check at launch, and on each return to the foreground, says "Checking
  /// for changes…" long enough for a test to see it, and to open a Photo
  /// Group meanwhile, on a slow runner too.
  @MainActor
  func readTheLibrary(takingSeconds seconds: Int) {
    setLaunchArgument("--reading-pace", to: "\(seconds)")
  }

  /// Under limited Access, opens the Stand-ins' picker with "Change Selected
  /// Photos", selects the Photos identified there, each a button named by
  /// its identifier, each once the one before is selected
  /// (`tapUntilItIsSelected()`), and closes it with Done, as the User does.
  @MainActor
  func selectInTheStandInsPicker(
    _ photos: [String], file: StaticString = #filePath, line: UInt = #line
  ) {
    let change = buttons["Change Selected Photos"]
    XCTAssertTrue(
      change.waitForExistence(timeout: 10), "no Change Selected Photos", file: file, line: line)
    change.tap()
    XCTAssertTrue(
      navigationBars["Select Photos"].waitForExistence(timeout: 5), "no picker", file: file,
      line: line)
    for photo in photos {
      XCTAssertTrue(
        buttons[photo].tapUntilItIsSelected(), "\(photo) is not selected", file: file, line: line)
    }
    buttons["Done"].tap()
  }

  /// Launches the app again on the store it left, as `launchAgainOnItsStore()`
  /// does, as the first launch after the update from spec 0001 finds it
  /// (`--store-of-spec-0001`): with the Analyses, the Decisions and the
  /// settings, which spec 0001 kept, and nothing else.
  @MainActor
  func launchAgainAsTheFirstTimeAfterTheUpdate() {
    launchArguments.append("--store-of-spec-0001")
    launchAgainOnItsStore()
  }

  /// Launches the app again on the store it left, as the User does after
  /// iOS terminated it.
  @MainActor
  func launchAgainOnItsStore() {
    launchArguments.removeAll { $0 == "--empty-store" }
    launch()
  }

  /// Launches the app again on the store it left, as `launchAgainOnItsStore()`
  /// does, on the Stand-ins of the Fixture named in place of its own: the
  /// library as the User changed it in Photos while the app was away, such
  /// as with a Photo saved, or deleted.
  @MainActor
  func launchAgainOnItsStore(onFixture fixture: String) {
    setLaunchArgument("--stand-ins", to: fixture)
    launchAgainOnItsStore()
  }
}

/// The Fixtures of different Photos, an hour apart, the first taken on 1 June
/// 2026 at 10:00 UTC (`GeneratedPhoto.firstDate` in Core), and copies of
/// each, the last saved as many weeks after its Photo as its number, from 1:
/// many-photo-groups and photo-groups-of-many-sizes. A Scan forms one Photo
/// Group of each Photo and its copies, whose newest Photo is that last copy.
enum PhotosWithCopiesWeeksLater {
  /// When the newest Photo of the Photo Group of the Photo of the number
  /// given was saved, its last copy, by which its row shows its day.
  static func newest(ofThePhotoGroupOf number: Int) -> Date {
    let photo = Date(timeIntervalSince1970: 1_780_308_000) + TimeInterval(number - 1) * 3_600
    return photo + TimeInterval(number) * 7 * 86_400
  }
}
