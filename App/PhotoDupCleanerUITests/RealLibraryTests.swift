import XCTest

/// The app on the simulator's own library, read through the PhotoKit adapter
/// (spec 0001, The photo library protocol), where iOS's own alert asks for
/// Access (ADR 0003): the smoke test, which analyzes with the Stand-in
/// analyzer, the app as the iPhone runs it, without a launch argument, iOS's
/// alert denied, the Readout of the Seed, the app changing nothing in the
/// library, with the Seed in it too, but for a Deletion, and a Deletion of
/// Photos of the Seed, which iOS's alert allows, or not (spec 0002,
/// Deletion).
///
/// They run on the stock photos of a new simulator alone
/// (`docs/research/vision-photokit-swiftdata-in-tests.md`), which only the
/// tests in the Readout change, by adding the Seed and removing it once done:
/// each checks the count that iOS's alert gives, and fails before the app
/// reads anything where it is another, since a library of other photos may
/// be a person's. Where a run stopped, as by a crash, while the library held
/// the Seed, the other photos are the Seed's, and only erasing the simulator
/// removes them all: PhotoKit hands out the Seed's hidden Photo no more.
///
/// No test keeps a screenshot of iOS's alert, since it shows four of the
/// library's photos, which are Apple's, and no photo enters the repo that is
/// not generated or in the public domain (CLAUDE.md, Data and secrets). For
/// the same reason, a test that scans the library keeps screenshots only of
/// elements that show text alone, never of the Photo Groups: the Scan's
/// counts, the Delete button, the Deletion's summary, what a Deletion came
/// to, and the Readout.
/// An alert left unanswered, as by a test that fails, would stay on the
/// screen after the app, into every later test and run on the simulator; so
/// each test answers it "Don’t Allow" once it is done.
final class RealLibraryTests: XCTestCase {
  /// The photos a new simulator's library holds.
  private static let stockPhotoCount = 6

  /// Whether PhotoKit tells no Photo's size on this simulator, as before
  /// iOS 27, which first tells a resource's size without loading its data
  /// (`PHAssetResource.dataSize`, `docs/research/background-scan-and-deletion.md`):
  /// the PhotoKit adapter then hands out none, and the Deletion's summary
  /// says nothing of the space it frees.
  private static let photoKitTellsNoSize =
    ProcessInfo.processInfo.operatingSystemVersion.majorVersion < 27

  override func setUp() {
    continueAfterFailure = false
    addTeardownBlock { @MainActor in
      let alert = XCUIApplication.iOSAlert
      if alert.exists { alert.answer("Don’t Allow") }
    }
  }

  /// The smoke test of spec 0001. Vision gives no usable results in the
  /// simulator (ADR 0003), so it analyzes with the Stand-in analyzer, which
  /// analyzes a Photo only where its thumbnail came: that the Scan analyzes
  /// every Photo shows that PhotoKit loaded each one's.
  @MainActor
  func testTheSmokeTestScansTheSimulatorsOwnLibraryThroughPhotoKit() throws {
    let app = XCUIApplication.onTheSimulatorsLibrary("--stand-in-analyzer")
    app.launch()

    let alert = firstScanAsksForAccess(in: app)
    let photos = try photoCount(in: alert)
    XCTAssertGreaterThan(photos, 0)
    alert.answer("Allow Full Access")

    app.assertTheScanEnds(analyzing: photos, of: photos)
    XCTAssertFalse(app.notChecked(matching: "[0-9]+ photos?").exists)
    screenshotOfTheCounts(
      "27-the-smoke-test-scans-the-simulators-own-library", in: app, analyzed: photos, of: photos)
  }

  /// Without a launch argument, the app runs as on the iPhone: on the
  /// PhotoKit adapter, with the Vision analyzer. Vision gives no usable
  /// results in the simulator (ADR 0003,
  /// `docs/research/vision-photokit-swiftdata-in-tests.md`), and what it
  /// gives depends on the iOS. Under iOS 26 it fails, so the Scan counts
  /// every Photo of the library as not analyzed, where the Stand-in analyzer
  /// analyzes them all, as the smoke test shows. Under iOS 27, as on CI, it
  /// returns one feature print for every Photo, so the Scan analyzes them
  /// all, and the counts no longer tell Vision from the Stand-in analyzer.
  @MainActor
  func testWithoutALaunchArgumentTheAppScansTheRealLibraryWithVision() throws {
    let app = XCUIApplication.onTheSimulatorsLibrary()
    app.launch()

    let alert = firstScanAsksForAccess(in: app)
    let photos = try photoCount(in: alert)
    alert.answer("Allow Full Access")

    let visionFails = ProcessInfo.processInfo.operatingSystemVersion.majorVersion < 27
    let analyzed = visionFails ? 0 : photos
    app.assertTheScanEnds(analyzing: analyzed, of: photos)
    if visionFails {
      XCTAssertTrue(app.notChecked(matching: "\(photos) photos?").exists)
    } else {
      XCTAssertFalse(app.notChecked(matching: "[0-9]+ photos?").exists)
    }
    screenshotOfTheCounts("04-without-a-launch-argument", in: app, analyzed: analyzed, of: photos)
  }

  /// The adapter reports iOS's answer as the model expects it: the screen of
  /// denied Access, which offers no Scan.
  @MainActor
  func testDeniedInIOSsAlertTheAppExplainsThatItCannotFindSimilarPhotos() throws {
    let app = XCUIApplication.onTheSimulatorsLibrary()
    app.launch()

    let alert = firstScanAsksForAccess(in: app)
    _ = try photoCount(in: alert)
    alert.answer("Don’t Allow")

    XCTAssertTrue(app.noAccessToPhotos.waitForExistence(timeout: 10))
    XCTAssertFalse(app.findSimilarPhotos.exists)
    screenshot("28-denied-in-ios-alert-the-app-explains-that-it-cannot-find-similar-photos")
  }

  /// The PhotoKit adapter on the Seed, in the Readout, which lists what the
  /// adapter hands out (spec 0001, The photo library protocol). The Readout
  /// asks for full Access, adds the Seed beside the stock photos once iOS's
  /// alert counts those alone, and hides the Seed's hidden Photo, which iOS
  /// asks about too. It loads every thumbnail and Original through the
  /// adapter, on an image manager that hands PhotoKit's results to the
  /// adapter off the main thread, and notes each request the adapter makes.
  /// Then it removes the Seed, which iOS asks about once more, and the
  /// library holds the stock photos alone again.
  ///
  /// Each section checks one criterion of ticket #10 and keeps its
  /// screenshot: the Photos the adapter hands out, their thumbnails, their
  /// Originals and that the adapter asks for each with network access
  /// allowed, and that no PhotoKit callback of the adapter runs code isolated
  /// to the main actor, which the Readout's count of results handed over off
  /// the main thread shows above each tab. The simulator's library is on the
  /// simulator alone, so no Original comes from iCloud Photos: the Readout
  /// shows the network access the request allowed, as the image manager saw
  /// it.
  @MainActor
  func testTheReadoutOfTheSeedShowsWhatThePhotoKitAdapterHandsOut() throws {
    let seeded = Date()
    let app = try readoutOfTheSeed()

    try XCTContext.runActivity(
      named: "The Photos handed out, in creation order"
    ) { _ in
      let photos = app.readoutRows("Photo")
      XCTAssertEqual(photos.count, Self.stockPhotoCount + 7)
      XCTAssertEqual(photos.filter { $0.name == "Not seeded" }.count, Self.stockPhotoCount)
      let created = try photos.map { try XCTUnwrap(Self.date(in: $0.lines[2], after: "Created ")) }
      XCTAssertEqual(created, created.sorted(), "The Photos are in creation order")
      let seed = photos.filter { $0.name != "Not seeded" }
      // Of the burst, its key photo alone, whichever of its frames iOS keys.
      let burst = try XCTUnwrap(seed.first { $0.name.hasPrefix("burst ") }).name
      let frame = try XCTUnwrap(Int(burst.dropFirst("burst ".count)))
      XCTAssertEqual(
        seed.map(\.name),
        ["favorite", "edited", "screenshot", burst, "513 wide", "512 wide", "511 wide"])
      XCTAssertEqual(
        seed.map { $0.lines[1] },
        [
          "4032 × 3024 · Favorite", "4032 × 3024 · Edited", "1179 × 2556 · Screenshot",
          "4032 × 3024", "513 × 385", "512 × 384", "511 × 383",
        ])
      XCTAssertEqual(
        seed.map { $0.lines[2].components(separatedBy: " · ").first },
        [
          "2008-05-01T10:00:00Z", "2010-06-15T10:00:00Z", "2012-08-08T20:00:00Z",
          "2014-07-04T10:00:0\(frame - 1)Z", "2020-01-01T10:00:00Z", "2021-01-01T10:00:00Z",
          "2022-01-01T10:00:00Z",
        ].map { "Created \($0)" })
      // Neither the video nor the hidden Photo, nor the burst's other frames.
      XCTAssertEqual(
        app.staticTexts["Seeded, Not Handed Out"].label,
        "Seeded, not handed out: "
          + (["video"] + (1...3).filter { $0 != frame }.map { "burst \($0)" } + ["hidden"])
          .joined(separator: ", "))
      for photo in seed {
        // The Readout added the Seed: so the library modified each then.
        let modified = try XCTUnwrap(Self.date(in: photo.lines[2], after: "Modified "))
        XCTAssertGreaterThan(modified, seeded.addingTimeInterval(-60), photo.name)
      }
      // The identifiers are PhotoKit's, by which the Readout names the
      // Seed's Photos.
      let identifiers = photos.map { $0.lines[3] }
      XCTAssertEqual(Set(identifiers).count, identifiers.count)
      for identifier in identifiers {
        XCTAssertNotNil(identifier.wholeMatch(of: /[0-9A-F-]{36}\/L0\/001/), identifier)
      }
      screenshot("29-the-adapter-hands-out-the-librarys-photos-in-creation-order")
      // The Photos are more than one screen holds.
      app.scrollDown(to: app.staticTexts["Photo \(photos.count)"])
      screenshot("30-the-adapter-hands-out-the-librarys-photos-in-creation-order-to-the-last")
      app.scrollUp(to: app.buttons["Thumbnails"])
    }

    try XCTContext.runActivity(
      named: "The sizes: none before iOS 27, and from it on the sum of each Photo's resources"
    ) { _ in
      let photos = app.readoutRows("Photo")
      let sizes = photos.map { $0.lines[4] }
      if Self.photoKitTellsNoSize {
        XCTAssertEqual(sizes, Array(repeating: "Size unknown", count: photos.count))
      } else {
        for photo in photos {
          let line = photo.lines[4]
          let bytes = try XCTUnwrap(
            line.wholeMatch(of: /Size ([0-9]+) bytes/).flatMap { Int($0.1) }, line)
          XCTAssertGreaterThan(bytes, 0, photo.name)
        }
      }
      screenshot("636-the-adapter-hands-out-the-sizes-of-the-photos-it-knows-from-ios-27-on")
    }

    XCTContext.runActivity(named: "The thumbnails: fitted into 512 × 512") { _ in
      app.buttons["Thumbnails"].tap()
      let thumbnails = app.readoutRows("Thumbnail")
      XCTAssertEqual(thumbnails.count, Self.stockPhotoCount + 7)
      for thumbnail in thumbnails {
        XCTAssertTrue(thumbnail.lines[1].hasSuffix(", on the iPhone"), thumbnail.lines[1])
      }
      XCTAssertEqual(
        thumbnails.filter { $0.name != "Not seeded" }.map { $0.lines[1] },
        [
          "4032 × 3024 → 512 × 384", "4032 × 3024 → 512 × 384", "1179 × 2556 → 236 × 512",
          "4032 × 3024 → 512 × 384", "513 × 385 → 512 × 384", "512 × 384 → 512 × 384",
          "511 × 383 → 511 × 383",
        ].map { $0 + ", on the iPhone" })
      screenshot("31-the-adapter-loads-thumbnails-fitted-into-512-by-512")
    }

    XCTContext.runActivity(
      named: "The Originals: at their full size, with network access allowed"
    ) { _ in
      app.buttons["Originals"].tap()
      let originals = app.readoutRows("Original")
      XCTAssertEqual(originals.count, Self.stockPhotoCount + 7)
      // As the image manager saw each request for an Original: it allowed
      // network access, which an Original only in iCloud Photos needs.
      let allowed = ", network access allowed"
      for original in originals {
        let line = original.lines[1]
        XCTAssertTrue(line.hasSuffix(allowed), "\(original.name): \(line)")
        let sizes = line.dropLast(allowed.count).components(separatedBy: " → ")
        XCTAssertEqual(sizes.count, 2, line)
        XCTAssertEqual(sizes.first, sizes.last, "\(original.name): the Original's own size")
      }
      XCTAssertEqual(
        originals.filter { $0.name != "Not seeded" }.map { $0.lines[1] },
        [
          "4032 × 3024 → 4032 × 3024", "4032 × 3024 → 4032 × 3024", "1179 × 2556 → 1179 × 2556",
          "4032 × 3024 → 4032 × 3024", "513 × 385 → 513 × 385", "512 × 384 → 512 × 384",
          "511 × 383 → 511 × 383",
        ].map { $0 + allowed })
      screenshot("32-the-adapter-loads-originals-at-their-full-size-with-network-access-allowed")
    }

    XCTContext.runActivity(named: "No PhotoKit callback on the main actor") { _ in
      // A thumbnail and an Original of each Photo, each one result, each
      // handed to the adapter off the main thread, where a handler isolated
      // to the main actor would have crashed the app.
      XCTAssertEqual(app.state, .runningForeground)
      XCTAssertEqual(
        app.staticTexts["Off The Main Thread"].label,
        "\(2 * (Self.stockPhotoCount + 7)) image results handed to the adapter off the main thread")
      screenshot("33-photokit-hands-the-adapter-its-results-off-the-main-thread")
    }

    XCTContext.runActivity(named: "The Seed removed") { _ in
      app.removeTheSeed()
      XCTAssertFalse(app.buttons["Remove the Seed"].exists)
      app.buttons["Photos"].tap()
      let photos = app.readoutRows("Photo")
      XCTAssertEqual(photos.count, Self.stockPhotoCount)
      XCTAssertEqual(photos.filter { $0.name == "Not seeded" }.count, Self.stockPhotoCount)
    }
  }

  /// The app changes nothing in the library but for a Deletion (spec 0002,
  /// user story 63), which the tests below check. The User does all else
  /// that the app offers, on the tabs that the Readout opens on the library
  /// with the Seed in it, which so holds one Photo Group: the
  /// Seed's three Photos on either side of 512 pixels, which show one image;
  /// the stock photos form none. The tabs read the library through the
  /// PhotoKit adapter, and analyze it with the Stand-in analyzer: a Scan, a
  /// Keeper marked, a Photo shown full-screen, the Photo Group reviewed with
  /// Done by a swipe on its row of the Similar Photos tab, as the Deletion's
  /// tests review it with Done on its screen, the Reviewed tab, the Deletion's
  /// summary of the Photo it does not keep, cancelled, which tells no space
  /// before iOS 27, as PhotoKit then tells no size, and "How similar" moved
  /// on the Settings, which the Reviewed tab opens.
  ///
  /// The Readout's Library tab lists the library as PhotoKit holds it, read
  /// without the adapter, before and after: each asset, every frame of the
  /// burst and the video too, with its modification date, favorite, edited
  /// and hidden status. PhotoKit hands out no hidden asset, so a Photo the
  /// app hid would be missing after, and one it showed again, as the Seed's
  /// hidden Photo, would be new. iOS asks the User before an app hides or
  /// deletes a Photo, so no alert of iOS's shows meanwhile; it asks nothing
  /// before an app marks one a favorite, which the lists show
  /// (`docs/research/vision-photokit-swiftdata-in-tests.md`).
  ///
  /// Like the smoke test, it keeps a screenshot of the Scan's counts, and
  /// besides one each of the Delete button, the Deletion's summary, and the
  /// Readout's way back below the tabs: elements that show text alone, never
  /// a photo of the library (ADR 0003).
  @MainActor
  func testTheAppChangesNothingInTheLibraryWhileTheUserDoesWhatItOffers() throws {
    let app = try readoutOfTheSeed("--stand-in-analyzer")
    let photos = Self.stockPhotoCount + 7
    app.buttons["Library"].tap()
    let before = app.readoutRows("Asset")
    // The Seed's assets but its hidden Photo: its seven Photos, the two
    // other frames of its burst, and its video.
    XCTAssertEqual(before.count, Self.stockPhotoCount + 10)
    XCTAssertEqual(before.filter { $0.name == "Not seeded" }.count, Self.stockPhotoCount)
    XCTAssertFalse(before.contains { $0.name == "hidden" })

    scanTheLibraryWithTheSeed(in: app)
    screenshotOfTheCounts(
      "84-the-app-scans-the-library-with-the-seed", in: app, analyzed: photos, of: photos)

    openTheSeedsPhotoGroup(in: app)
    XCTAssertEqual(app.grid.keepMarks.count, 1)
    // The newest of the Photos the Suggestion does not keep.
    try app.keepTheNewestPhotoNotKept()
    XCTAssertEqual(app.grid.keepMarks.count, 2)

    app.openFullScreen(photo: 2)
    XCTAssertTrue(app.images["Original"].waitForExistence(timeout: 30))
    app.closeTheFullScreenView(photos: 3)
    reviewThePhotoGroupWithASwipe(in: app)

    // The one Photo of the reviewed Photo Group that is not a Keeper, which
    // the Delete button pinned on the Reviewed tab counts. Of the button
    // alone: the list above it shows the Seed's Photos.
    app.assertTheDeleteButtonDeletes(photos: 1)
    XCTAssertTrue(app.reviewedTab.isSelected)
    screenshot(
      "716-on-the-real-library-the-reviewed-tab-pins-the-delete-button", of: app.deleteButton)
    // The summary shows text alone.
    app.openTheDeletionSummary()
    XCTAssertTrue(app.staticTexts["1 photo will be deleted"].exists)
    let space = app.staticText(
      matching: "Frees about [0-9.,]+ [kMG]?B once Recently Deleted is emptied")
    if Self.photoKitTellsNoSize {
      XCTAssertFalse(space.waitForExistence(timeout: 5), "a size before iOS 27")
    } else {
      XCTAssertTrue(space.waitForExistence(timeout: 10), "no size from iOS 27 on")
    }
    // Of the summary alone: the edge of the screen behind its sheet may show
    // the stock photos.
    screenshot(
      "637-on-the-real-library-the-summary-tells-the-space-from-ios-27-on",
      of: app.collectionViews.containing(.button, identifier: "Confirm Deletion").firstMatch)
    app.navigationBars["Delete Photos"].buttons["Cancel"].tap()
    XCTAssertTrue(app.confirmDeletion.waitForNonExistence(timeout: 10))

    openTheSettings(in: app, on: .reviewed)
    let howSimilar = app.howSimilar
    let unmoved = howSimilar.value as? String
    howSimilar.adjustUntilItsValueChanges(toNormalizedSliderPosition: 0.8)
    XCTAssertNotEqual(howSimilar.value as? String, unmoved)
    closeTheSettings(in: app, on: .reviewed)

    XCTAssertFalse(XCUIApplication.iOSAlert.exists, "iOS asks about a change to the library")
    // Below the tabs, the Readout names what a Deletion would delete, and
    // offers its way back: text alone.
    let wayBack = app.otherElements["Way Back"]
    XCTAssertTrue(wayBack.buttons["Back to the Readout"].exists)
    XCTAssertLessThanOrEqual(app.tabBar.frame.maxY, wayBack.frame.minY)
    screenshot("717-below-the-tabs-the-readout-offers-its-way-back", of: wayBack)
    let after = libraryOnceBackInTheReadout(app)
    XCTAssertEqual(after.map(\.lines), before.map(\.lines))
  }

  /// A Deletion on the real library (spec 0002, Deletion), of Photos of the
  /// Seed alone: the two of its three Photos on either side of 512 pixels
  /// that the Suggestion of their Photo Group does not keep, which the
  /// Readout names before iOS asks, so that no stock photo is among them.
  /// iOS asks once, and once allowed deletes them to Recently Deleted: the
  /// Readout's Library tab, read without the adapter, lists every asset as
  /// it was, less those two.
  @MainActor
  func testADeletionDeletesThePhotosOfTheSeedChosenAndChangesNothingElse() throws {
    let app = try readoutOfTheSeed("--stand-in-analyzer")
    app.buttons["Library"].tap()
    let before = app.readoutRows("Asset")
    let chosen = try reviewTheSeedsPhotoGroupForADeletion(in: app)

    app.confirmTheDeletion()
    iOSAsksToDelete(photos: chosen.count).answer("Delete")

    app.assertTheDeletionCameTo("2 Photos Deleted")
    screenshot(
      "633-on-the-real-library-ios-deletes-the-photos-chosen-once-allowed", of: app.deletionResult)
    app.doneWithTheDeletion.tap()
    XCTAssertTrue(app.doneWithTheDeletion.waitForNonExistence(timeout: 10))
    XCTAssertEqual(app.staticTexts["To Delete"].label, "To delete: none")

    let after = libraryOnceBackInTheReadout(app)
    XCTAssertEqual(
      after.map(\.withoutItsPosition),
      before.filter { !chosen.contains($0.name) }.map(\.withoutItsPosition))
    screenshot("634-the-readout-lists-the-library-as-it-was-less-the-photos-deleted")
  }

  /// "Don’t Allow" in iOS's question deletes nothing, and the app keeps the
  /// review, as the Stand-ins' tests show of the Photo Groups.
  @MainActor
  func testDontAllowInIOSsQuestionDeletesNothing() throws {
    let app = try readoutOfTheSeed("--stand-in-analyzer")
    app.buttons["Library"].tap()
    let before = app.readoutRows("Asset")
    let chosen = try reviewTheSeedsPhotoGroupForADeletion(in: app)

    app.confirmTheDeletion()
    iOSAsksToDelete(photos: chosen.count).answer("Don’t Allow")

    // Declined, and nothing came back for review: the Deletion closes, and
    // tells no failure.
    XCTAssertTrue(app.navigationBars["Delete Photos"].waitForNonExistence(timeout: 30))
    XCTAssertFalse(app.deletionResult.exists)
    app.assertTheDeleteButtonDeletes(photos: chosen.count)

    let after = libraryOnceBackInTheReadout(app)
    XCTAssertEqual(after.map(\.lines), before.map(\.lines))
    screenshot("635-after-dont-allow-in-ios-question-the-library-is-as-it-was")
  }

  /// Opens the app's tabs on the library with the Seed, from the Readout,
  /// and scans it on the Similar Photos tab until the Scan is complete. The
  /// Readout has full Access already, so the Scan asks for nothing.
  @MainActor
  private func scanTheLibraryWithTheSeed(in app: XCUIApplication) {
    app.buttons["Open the Tabs"].tap()
    app.scanUntilItIsComplete(photos: Self.stockPhotoCount + 7)
  }

  /// Opens the Seed's Photo Group, of its three Photos on either side of 512
  /// pixels, on the Similar Photos tab: the only one, as the stock photos
  /// form none.
  @MainActor
  private func openTheSeedsPhotoGroup(in app: XCUIApplication) {
    app.assertTheTabs(toReview: [3], reviewed: [])
    let photoGroup = app.photoGroups.firstMatch
    assertPhotoGroup(photoGroup, photos: 3)
    photoGroup.tap()
    app.assertThePhotoGroupScreenShows(photos: 3)
  }

  /// Reviews the Seed's Photo Group with Done on its screen. No other Photo
  /// Group is left to review, so Done returns to the list, whose "Go to
  /// Reviewed" opens the Reviewed tab, which lists it.
  @MainActor
  private func reviewThePhotoGroupWithDone(in app: XCUIApplication) {
    app.done.tap()
    goToTheReviewedTabOnceNoPhotoGroupIsLeftToReview(in: app)
  }

  /// Reviews the Seed's Photo Group, open on its screen, with Done by a full
  /// swipe to the left on its row of the Similar Photos tab, as the User
  /// does from the list. No other Photo Group is left to review, so the list
  /// says "All groups reviewed", whose "Go to Reviewed" opens the Reviewed
  /// tab, which lists it.
  @MainActor
  private func reviewThePhotoGroupWithASwipe(in app: XCUIApplication) {
    app.backToSimilarPhotos.tap()
    app.assertTheTabLists(photoGroupsOf: [3])
    app.photoGroups.firstMatch.swipeAllTheWay(.left)
    goToTheReviewedTabOnceNoPhotoGroupIsLeftToReview(in: app)
  }

  /// Waits until the Similar Photos tab says "All groups reviewed", and its
  /// list is empty, and goes to the Reviewed tab with its "Go to Reviewed",
  /// which lists the Seed's Photo Group alone.
  @MainActor
  private func goToTheReviewedTabOnceNoPhotoGroupIsLeftToReview(in app: XCUIApplication) {
    XCTAssertTrue(app.allPhotoGroupsReviewed.waitForExistence(timeout: 10))
    app.assertTheTabLists(photoGroupsOf: [])
    app.goToReviewed.tap()
    XCTAssertTrue(app.reviewedTab.wait(for: \.isSelected, toEqual: true, timeout: 10))
    app.assertTheTabLists(photoGroupsOf: [3])
  }

  /// Scans the library with the Seed, from the Readout, reviews the Seed's
  /// Photo Group with Done, keeping its Suggestion's Keeper, and returns the
  /// names in the Seed of the Photos a Deletion would delete, as the Readout
  /// names them below the tabs: two of the Seed's three on either side of
  /// 512 pixels, and no stock photo, which form no Photo Group.
  @MainActor
  private func reviewTheSeedsPhotoGroupForADeletion(in app: XCUIApplication) throws -> [String] {
    scanTheLibraryWithTheSeed(in: app)
    openTheSeedsPhotoGroup(in: app)
    reviewThePhotoGroupWithDone(in: app)
    app.assertTheDeleteButtonDeletes(photos: 2)
    let toDelete = app.staticTexts["To Delete"].label
    let chosen = try XCTUnwrap(toDelete.wholeMatch(of: /To delete: (.+)/)).1
      .components(separatedBy: ", ")
    XCTAssertEqual(chosen.count, 2, toDelete)
    XCTAssertTrue(
      Set(chosen).isSubset(of: ["513 wide", "512 wide", "511 wide"]),
      "Not the Seed's Photos alone: \(toDelete)")
    return chosen
  }

  /// iOS's alert that asks to delete that many photos, once it has come,
  /// with the app's name.
  @MainActor
  private func iOSAsksToDelete(photos: Int) -> XCUIElement {
    let alert = XCUIApplication.iOSAlert
    XCTAssertTrue(
      alert.staticText(matching: "(?i).*delete \(photos) photos.*").waitForExistence(timeout: 30),
      "iOS did not ask to delete \(photos) photos")
    XCTAssertTrue(alert.staticText(matching: ".*“Photo Cleaner”.*").exists)
    return alert
  }

  /// Returns from the app's tabs to the Readout, and returns the rows of its
  /// Library tab once it has read the library again, which it does once the
  /// tabs close.
  @MainActor
  private func libraryOnceBackInTheReadout(_ app: XCUIApplication) -> [ReadoutRow] {
    app.buttons["Back to the Readout"].tap()
    XCTAssertTrue(app.staticTexts["Asset 1"].waitForExistence(timeout: 120))
    return app.readoutRows("Asset")
  }

  /// Opens the Readout on the simulator's own library, with the launch
  /// arguments given besides, once iOS's alert says that it holds the stock
  /// photos alone, and returns the app once the Readout lists the Photos with
  /// the Seed. The test removes the Seed once it is done, even where it
  /// fails: the next run, and every later test of the real library, would
  /// otherwise find other photos than the stock ones.
  @MainActor
  private func readoutOfTheSeed(_ arguments: String...) throws -> XCUIApplication {
    let app = XCUIApplication.onTheSimulatorsLibrary("--readout")
    app.launchArguments += arguments
    app.launch()
    let alert = alertAskingForAccess()
    _ = try photoCount(in: alert)
    addTeardownBlock { @MainActor in app.removeTheSeed() }
    alert.answer("Allow Full Access")

    let failure = app.staticText(matching: "Failed: .*")
    XCTAssertTrue(
      alert.staticText(matching: ".*hide this photo.*").waitForExistence(timeout: 60),
      failure.exists ? failure.label : "iOS did not ask to hide the Seed's hidden Photo")
    alert.answer("Hide")
    XCTAssertTrue(
      app.staticTexts["Photo 1"].waitForExistence(timeout: 120),
      failure.exists ? failure.label : "The Readout lists no Photo")
    return app
  }

  /// The date in ISO 8601 that follows the prefix in the line, such as
  /// "Created 2008-05-01T10:00:00Z · Modified …".
  private static func date(in line: String, after prefix: String) -> Date? {
    guard let start = line.range(of: prefix)?.upperBound else { return nil }
    return ISO8601DateFormatter().date(from: String(line[start...].prefix(20)))
  }

  /// Taps Find Similar Photos before the first Scan, where iOS has not yet
  /// asked for Access, and returns iOS's alert, which asks only then.
  @MainActor
  private func firstScanAsksForAccess(in app: XCUIApplication) -> XCUIElement {
    XCTAssertTrue(app.findSimilarPhotos.waitForExistence(timeout: 10))
    XCTAssertTrue(app.noSimilarPhotosYet.exists)
    XCTAssertFalse(XCUIApplication.iOSAlert.exists)

    app.startAScan()
    return alertAskingForAccess()
  }

  /// iOS's alert that asks for Access, once it has come, with the app's name
  /// and its purpose string. The first on a simulator just booted can take
  /// longer than 10 seconds, as it took 11 on CI's runner.
  @MainActor
  private func alertAskingForAccess() -> XCUIElement {
    let alert = XCUIApplication.iOSAlert
    XCTAssertTrue(alert.waitForExistence(timeout: 60), "iOS did not ask for Access")
    XCTAssertTrue(
      alert.staticText(matching: ".*“Photo Cleaner”.*").waitForExistence(timeout: 5))
    XCTAssertTrue(
      alert.staticTexts[XCUIApplication.purposeString].waitForExistence(timeout: 5))
    return alert
  }

  /// Keeps a screenshot of the row of the Scan's counts alone, "n of m photos
  /// checked" and the line below it, under the name given. Below that row
  /// the screen lists the Photo Groups, whose thumbnails would be photos of
  /// the simulator's library, which are Apple's; the screenshot leaves them
  /// out whether there are any or not, which the stock photos decide.
  @MainActor
  private func screenshotOfTheCounts(
    _ name: String, in app: XCUIApplication, analyzed: Int, of photos: Int
  ) {
    let counts = app.cells.containing(
      NSPredicate(format: "label == %@", "\(analyzed) of \(photos) photos checked")
    ).firstMatch
    XCTAssertTrue(counts.exists, "No row shows the Scan's counts")
    screenshot(name, of: counts)
  }

  /// How many Photos the library holds, as iOS's alert says, such as
  /// "6 Photos": the stock photos alone, or the test fails.
  @MainActor
  private func photoCount(in alert: XCUIElement) throws -> Int {
    let count = alert.staticText(matching: "[0-9]+ Photos?")
    XCTAssertTrue(count.waitForExistence(timeout: 5))
    let photos = try XCTUnwrap(Int(count.label.prefix { $0.isNumber }))
    XCTAssertEqual(
      photos, Self.stockPhotoCount,
      "The simulator's library holds other photos than its stock photos, which may be a person's;"
        + " where they are the Seed of a run that stopped, erase the simulator")
    return photos
  }
}

extension XCUIElement {
  /// Taps the button of iOS's alert, until the button goes: the alert is
  /// there for XCUITest before it has appeared on the screen, and a tap until
  /// then goes nowhere. It waits for the button, not the alert, to go, since
  /// iOS may ask its next question at once, in an alert that this query
  /// finds in place of the one answered. On iOS 27, XCUITest finds each
  /// button of the alert twice, the one inside the other, so it taps the
  /// first.
  @MainActor
  fileprivate func answer(_ button: String) {
    let choice = buttons[button].firstMatch
    for _ in 0..<5 {
      choice.tap()
      if choice.waitForNonExistence(timeout: 2) { return }
    }
    XCTFail("iOS's alert stayed after five taps on “\(button)”")
  }
}

extension XCUIApplication {
  /// The app on the simulator's own library, with the launch arguments given,
  /// where iOS has not yet asked it for Access, as on a new simulator: a grant
  /// would last until the simulator is erased.
  @MainActor
  fileprivate static func onTheSimulatorsLibrary(_ arguments: String...) -> XCUIApplication {
    let app = withItsLogOffStandardError()
    app.launchArguments = arguments
    app.resetAuthorizationStatus(for: .photos)
    return app
  }

  /// The rows of the Readout's tab shown, each of the kind given, "Photo",
  /// "Thumbnail" or "Original", in the order the adapter handed out the
  /// Photos, or "Asset", in the order of the Library tab, by the
  /// accessibility identifier each row carries, such as "Photo 1"
  /// (`App/PhotoDupCleaner/ReadoutView.swift`).
  @MainActor
  fileprivate func readoutRows(_ kind: String) -> [ReadoutRow] {
    var rows: [ReadoutRow] = []
    while true {
      let row = staticTexts["\(kind) \(rows.count + 1)"]
      guard row.exists else { return rows }
      rows.append(ReadoutRow(lines: row.label.components(separatedBy: "\n")))
    }
  }

  /// Removes the Seed from the library, where the Readout still holds it, and
  /// answers iOS's question "Delete": first "Don’t Allow" to a question left
  /// up, as by a test that failed while iOS asked to hide the Seed's hidden
  /// Photo, which the removal then removes all the same. Where a test failed
  /// on the tabs that the Readout opened, it first returns to the Readout,
  /// which then reads the library again before it offers to remove the
  /// Seed.
  @MainActor
  fileprivate func removeTheSeed() {
    let alert = XCUIApplication.iOSAlert
    if alert.exists { alert.answer("Don’t Allow") }
    let remove = buttons["Remove the Seed"]
    let returned = returnToTheReadout()
    guard remove.waitForExistence(timeout: returned ? 120 : 10) else { return }
    remove.tap()
    XCTAssertTrue(alert.staticText(matching: ".*delete.*").waitForExistence(timeout: 30))
    alert.answer("Delete")
    XCTAssertTrue(remove.waitForNonExistence(timeout: 60))
  }

  /// Closes the tabs that the Readout opened, where they are open, with what
  /// a test that failed there left over them: the full-screen view, which
  /// hides them, or the Settings, by their own Done. The Photo Group
  /// screen's Done it leaves alone, since it would review the Photo Group,
  /// and open the next one: its button "Back to the Readout" closes the tabs
  /// from there too. It tells whether it closed them.
  @MainActor
  fileprivate func returnToTheReadout() -> Bool {
    var closed = false
    for close in [buttons["Close"], doneOnTheSettings] where close.exists {
      close.tap()
      closed = true
    }
    let back = buttons["Back to the Readout"]
    guard closed ? back.waitForExistence(timeout: 10) : back.exists else { return false }
    back.tap()
    return true
  }
}

/// A row of the Readout: its lines, the first of which is its position and
/// the name of the Seed's Photo it shows, or "Not seeded", such as
/// "1. favorite".
private struct ReadoutRow {
  let lines: [String]

  var name: String {
    lines[0].split(separator: ". ", maxSplits: 1).last.map(String.init) ?? ""
  }

  /// Its lines, with its name in place of its position and name, so that
  /// rows of two lists compare where a Deletion moved them up.
  var withoutItsPosition: [String] {
    [name] + lines.dropFirst()
  }
}
