# Vision, PhotoKit and SwiftData under test

What runs where, found by running code on 2026-11-28: macOS 27.2 on Apple Silicon, Xcode 27.2, Swift 6.4, and the simulator iPhone 17 under iOS 26.3. Every image was generated with CoreGraphics. Each line says whether it was run or only read in the SDK.

## Vision on the Mac, under `swift test`: works

Run, in a Swift package in Swift 6 mode, with the API of iOS 18 and macOS 15 and with the older `VN…` API.

- **The newer API**: `GenerateImageFeaturePrintRequest` → `FeaturePrintObservation`; `CalculateImageAestheticsScoresRequest` → `ImageAestheticsScoresObservation` (`overallScore`, `isUtility`); `DetectFaceCaptureQualityRequest` → `[FaceObservation]` with `captureQuality?.score`. A request runs with `try await request.perform(on: cgImage)`. Its observations are `Sendable`, `Codable` and `Hashable`.
- **A feature print** is 768 `Float`s: 3072 bytes as `data`, 3412 through `PropertyListEncoder`, about 4351 through `JSONEncoder`. Each round trip gives distance 0 to the original.
- **The two APIs measure distance on different scales.** The older `computeDistance` is the Euclidean distance; the newer `distance(to:)` is its square. A threshold found with one does not hold for the other.
- **The two APIs do not mix.** A `FeaturePrintObservation` made from a `VNFeaturePrintObservation` throws "The revisions of the observations do not match." when compared with one the newer API made.
- **The compute device moves the values a little**: the same pair measured 0.1034 on the CPU and 0.1038 by default.

Distances from one generated image, as a first sense of the scale, not as thresholds for photos:

| Compared with                  | Older API | Newer API |
| ------------------------------ | --------- | --------- |
| an exact copy                  | 0.0       | 0.0       |
| itself as a JPEG, quality 0.9  | 0.104     | 0.011     |
| itself, its shapes moved 40 px | 0.126     | 0.016     |
| itself at half size, JPEG 0.6  | 0.432     | 0.187     |
| itself at a quarter, JPEG 0.3  | 0.556     | 0.309     |
| a different image              | 1.12–1.19 | 1.25–1.42 |

- **Aesthetics**: both APIs return the same scores; generated images scored 0.31 to 0.56, none as utility.
- **Face capture quality**: both APIs run and find no face in a generated image, not even a drawn one. Scores on real faces are unknown.

## Vision on the analyzer's thumbnails

Run on 2026-11-29, on the same Mac, macOS 27.2 and Xcode 27.2, with the newer API's default compute device, while building the Vision analyzer (`Core/Tests/PhotoDupCleanerCoreTests/VisionAnalyzerTests.swift`). The images are `GeneratedImage`'s, shapes on a gradient, at the seeds named, unless a line says otherwise. A copy is made of the image at its size, and Vision sees each one's thumbnail, fitted into 512 × 512 as the photo library hands it to a Scan, unless a line says otherwise.

**How large the image is decides much of a copy's distance.** Vision sees a thumbnail of 512 × 384 in each case:

| Image                     | JPEG 0.9      | Half size, plain | Half size, then JPEG 0.6 |
| ------------------------- | ------------- | ---------------- | ------------------------ |
| 4032 × 3024, seeds 1–4    | 0.0021–0.0114 | 0.0000–0.0001    | 0.0031–0.0165            |
| 2048 × 1536, seeds 1–4    | 0.0112–0.0518 | 0.0001–0.0007    | 0.0109–0.0686            |
| 1024 × 768, seeds 1–4     | 0.0039–0.0794 | 0.0000           | 0.2131–0.2725            |

A half-size copy of an image of 1024 × 768 or more has a thumbnail of the same size as the image's own, so Vision barely tells them apart.

**Where Vision sees the copy's own size**, as with a copy smaller than 512 × 512, the copy lies farther away. On images of 512 × 384 themselves, seeds 1–3:

- a plain half-size copy, 256 × 192: 0.289, 0.153 and 0.389, above the default Duplicate threshold of 0.10;
- a JPEG copy at quality 0.9: 0.077, 0.165 and 0.169.

So a copy smaller than 512 px across, which Vision sees at its own size, or a copy of about 512 px across saved again at JPEG quality 0.6, may fall outside the Duplicate tier at its default. Real Photos may behave otherwise: this is for the User's checklist (`docs/setup.md`).

**Different `GeneratedImage`s lie close together for Vision**: 0.16–0.46 over the 36 pairs of seeds 1–9, closer than the default Similar threshold of 0.5. Vision sees shapes on a gradient as one kind of image, whatever their colors and places. This does not touch the Stand-ins, whose analyzer works on the pixels. Drawings of different kinds lie 0.72–1.33 apart: stripes, a checkerboard, rings, a landscape, a page of text and `GeneratedImage`'s shapes (`Drawing` in the tests).

- **The app's own Distance** from the stored 768 `Float`s equals `distance(to:)` within 1e-4 on these images.
- **Utility**: a page of drawn text is a utility image, with an overall score of 0.0. The landscape and the shapes are not.
- **Small images**: all three requests take images as small as 2 × 3 pixels and an image of one gray level without an error.
- **Face capture quality on regions**: given regions through `inputFaceObservations`, the request scores them even where they hold no face, at about 0.40.

## Vision in the simulator: unusable for these three requests

Run, in a package test and inside an app.

- By default, feature print and aesthetics fail with "Failed to create espresso context.", and face capture quality with "Could not create inference context".
- Forced onto the CPU they return without an error, and the results do not depend on the image: every feature print is the same vector, every `overallScore` is -0.92, every face quality 1.0. **A test that only checks for an error passes on wrong data.**
- **Under iOS 27.2 they no longer fail by default**, seen through the app alone, not in a package test: on CI's runner (image `xcode-27`, the simulator iPhone 17 under iOS 27.2, Xcode 27.2, on 2026-11-29), the app without a launch argument analyzed all six stock photos, "6 of 6 Photos analyzed", and grouped them into one Duplicate Cluster of Largest Distance 0.00, so every feature print was the same, as forced onto the CPU above.
- Other requests work there (`RecognizeTextRequest`, `DetectRectanglesRequest`), so the image reaches Vision.

Real values for these requests come only from the Mac or a device.

## The simulator's photo library: seeding and fetching work, the access grant by command does not

Run, on a simulator made for it, with an app and XCUITests.

- **Seeding**: `xcrun simctl addmedia <device> <files>` adds PNG, JPEG and HEIC, with file name and pixel size kept. The same file added twice makes two photos.
- **A new or erased simulator holds six stock photos** already.
- **The creation date** is the EXIF `DateTimeOriginal`, read as local time, for JPEG and HEIC, and the file's modification time where there is none.
- **Access**: `simctl privacy grant photos-add` works. `simctl privacy grant photos` exits 0 and grants nothing for reading: the status stays `notDetermined` and the alert appears. A UI test taps the alert through springboard: `XCUIApplication(bundleIdentifier: "com.apple.springboard").alerts.firstMatch.buttons["Allow Full Access"]`. The grant lasts until the simulator is erased.
- **Fetching**: once allowed, `PHAsset.fetchAssets(with: .image, options:)` returns the photos with their dates.
- **Deleting**: `PHAssetChangeRequest.deleteAssets` raises the system's alert, "Allow … to delete N photos?", with "Don’t Allow" and "Delete". A UI test taps it through springboard, and the photos are gone about 2 s later. What "Don’t Allow" returns was run later: see the Deletion of the app below.
- **A Swift 6 trap**: `performChanges { … }` called from a `@MainActor` method crashes, since the closure inherits the main actor and runs on PhotoKit's queue. The closure is built in a `nonisolated` function.
- **Resetting**: deleting through PhotoKit takes about 2 s and removes the stock photos too. `simctl erase` with a new boot takes about 30 s, and removes the app and its grants.

## Access dialogs in the simulator

Run on 2026-11-29, on the simulator iPhone 17 under iOS 26.3.1, with Xcode 27.2, while building the app's handling of Access (`App/PhotoDupCleaner/AccessViews.swift`).

- **The limited-library picker** is `presentLimitedLibraryPicker(from:)`, a method that PhotosUI adds to `PHPhotoLibrary`. An app that names no symbol of PhotosUI is linked without it, though it imports PhotosUI, and the call then crashes with an unrecognized selector; the project links PhotosUI with `-framework PhotosUI` in `OTHER_LDFLAGS`. Linked, the call presents nothing while the app's status is `notDetermined`: the picker shows only under limited Access as iOS itself reports it. So the Stand-ins, whose Access is their own, have their own picker.
- **Settings**: opening `UIApplication.openSettingsURLString` brings Settings to the foreground at its root, with a link back to the app in the status bar, and not at the app's page, though the app has one (Settings → Apps → Photo Dup Cleaner). It did so through SwiftUI's `openURL` and through `UIApplication.shared.open` alike, with Settings running before or not, with a grant of `photos-add` that gave the page a Photos row, and with a `Settings.bundle` in the app. Run again the same day, on the same simulator and Xcode, it still showed the root 8 s after the tap: with the app launched by `simctl launch` rather than by XCUITest, with a bundle ID without the hyphen (`de.timpankoke.PhotoDupCleaner`), and on a second and third tap, with Settings running from the first. Settings left on the app's page beforehand stays there, so a test that opens that page itself shows nothing about the button. The root's first row is the Apple Account the simulator is signed in to, if any, so a test keeps no screenshot of it. Whether the iPhone shows the app's page is for the User's checklist (`docs/setup.md`, section 4).
- **No link opens a page of Settings there**: run once more the same day, on the same simulator and Xcode, with `xcrun simctl openurl`. The private links `App-prefs:root=General`, `App-prefs:root=Privacy&path=PHOTOS` and `App-prefs:root=Apps&path=<bundle ID>` also bring Settings up at its root, with Settings running before or not; `app-settings:`, `prefs:root=<bundle ID>` and `settings-navigation://com.apple.Settings.Apps/<bundle ID>` do not open at all (`LSApplicationWorkspaceErrorDomain` error 115). So the Stand-ins bring their own page of the app in Settings, as they bring their own picker (`App/PhotoDupCleaner/StandInAccessDialogs.swift`). A newer simulator runtime was not tried: this Mac holds iOS 26.3.1 alone, while Xcode 27.2 builds with the SDK of iOS 27.2.
- **What Apple documents for that URL**, read, not run: [`openSettingsURLString`](https://developer.apple.com/documentation/uikit/uiapplication/opensettingsurlstring) is "the URL string you use to deep link to your app's custom settings in the Settings app", and opening it launches Settings and displays "your app's custom settings, if it has any".

## The PhotoKit adapter on the simulator's own library

Run on 2026-11-29, on the simulator iPhone 17 under iOS 26.3.1, with Xcode 27.2, while building the PhotoKit adapter (`App/PhotoDupCleaner/PhotoKitLibrary.swift`) and its UI tests (`App/PhotoDupCleanerUITests/RealLibraryTests.swift`). The library held the six stock photos and nothing else.

- **iOS's alert** for full Access reads "“Photo Dup Cleaner” would like full access to your Photo Library.", with the purpose string, four of the library's photos, their count ("6 Photos"), and the buttons "Limit Access...", "Allow Full Access" and "Don’t Allow", the last with a typographic apostrophe. Springboard shows it, as `XCUIApplication(bundleIdentifier: "com.apple.springboard").alerts.firstMatch`. Its photos are the library's, so a test keeps no screenshot of it.
- **A tap can go nowhere**: XCUITest finds the alert, and its buttons, while it still appears, before it shows on the screen. Once, on the first test after a boot, the tap on "Don’t Allow" then changed nothing, and the request never returned. The tests tap again until the alert goes.
- **The alert outlives the app**: an alert left unanswered stayed on the screen after XCUITest terminated the app and launched it again, over the Home Screen too, and so failed every later test that looked for it. Shutting the simulator down cleared it. So did a tap on "Don’t Allow" in a teardown block of the test (`addTeardownBlock`), which XCTest runs after a failure too: a test that failed with the alert up left none for the next test.
- **Asking again**: `XCUIApplication.resetAuthorizationStatus(for: .photos)` before the launch brings the alert back at the next request, where a grant would otherwise last until the simulator is erased. It works where `simctl privacy grant photos` does not.
- **Thumbnails**: `requestImage` with `.highQualityFormat`, `.exact` and `.aspectFit` into 512 × 512 delivered each stock photo at its size fitted into 512 × 512, as `PixelSize.thumbnailSize` computes it: 512 × 340 of 4288 × 2848, 342 × 512 of 1668 × 2500, 512 × 342 of 3000 × 2002, 512 × 384 of 4032 × 3024. Each came upright (`imageOrientation` `.up`), without network access.
- **The result handler ran on the main thread** each time, as `PHImageManager.h` says of an asynchronous request. The header also says that a cancelled request "may not be called at all", read, not run: so the adapter ends a cancelled request itself.
- **The app without a launch argument**, on PhotoKit and Vision, counted the six photos and analyzed none: "0 of 6 Photos analyzed", "6 Photos could not be analyzed", since Vision fails in the simulator (above).

The same tests, run on CI's runner on 2026-11-29 (image `xcode-27`, the simulator iPhone 17 under iOS 27.2, Xcode 27.2), on a simulator booted for the run, with the same six stock photos:

- **XCUITest finds each button of iOS's alert twice**, one inside the other, both with its label and identifier, such as `kTCCServicePhotos-allow-button`. So `alert.buttons["Allow Full Access"].tap()` fails with "Multiple matching elements found"; `.firstMatch` taps it. XCUITest also warns that it computed the alert's type as Alert from the legacy attributes and as Sheet from the modern one; `alerts.firstMatch` still found it.
- **The first alert for Access came about 11 s after the tap** that asked for it, on the first test of the real library in the run; later ones came within 2 s.
- **The app without a launch argument** analyzed all six: see Vision in the simulator, above.

## Seeding the simulator's library through PhotoKit

Run on 2026-11-29, on the simulator iPhone 17 under iOS 26.3.1, with Xcode 27.2, from an app with full Access, while building the Seed and the Readout (`App/PhotoDupCleaner/Seed.swift`, `App/PhotoDupCleaner/ReadoutView.swift`). Every image was generated in code. What the library held was read through PhotoKit, and in the simulator's `Photos.sqlite`.

- **Adding**: `PHAssetCreationRequest` adds an image from its data and a video from its file, with the creation date set on the request, and iOS asks nothing, also where the request sets `isFavorite` or `isHidden`. The modification date is the time of adding.
- **An edit**: a `PHContentEditingOutput(placeholderForCreatedAsset:)`, with adjustment data and a JPEG written to its `renderedContentURL`, set as the creation request's `contentEditingOutput`, adds an asset with `hasAdjustments`, whose current version is that JPEG.
- **A screenshot**: a PNG or a JPEG whose EXIF `UserComment` is "Screenshot" becomes an asset of the subtype `photoScreenshot`.
- **A burst**: JPEGs that carry the same identifier in Apple's maker note (`kCGImagePropertyMakerAppleDictionary`), under the tag "11", become one burst, and the first by creation date `representsBurst`. A fetch without `includeAllBurstAssets` hands out that one alone, by local identifiers too.
- **A video**: a `.mov` of gray frames written with `AVAssetWriter` becomes a video, which a fetch of `.image` leaves out.
- **Hidden**: a hidden asset is handed out to the app no more: neither by a fetch with `includeHiddenAssets` nor by its local identifier. Hiding an asset that exists asks "Allow “Photo Dup Cleaner” to hide this photo?", with "Don’t Allow" and "Hide". A `PHAsset` fetched before it was hidden still deletes it, while the app runs; once the app has ended, only erasing the simulator removes it.
- **Deleting**: what `deleteAssets` deletes goes to Recently Deleted. Neither those nor hidden assets count in iOS's alert for Access: it said "6 Photos" while the library held 22 deleted and 2 hidden assets besides the stock photos.
- **Marking a favorite**, run on 2026-11-30 on the same simulator and Xcode, from the app with full Access, while building the test that the app changes nothing in the library (`RealLibraryTests`): a `PHAssetChangeRequest` that marks an asset of the library a favorite asks the User nothing, unlike hiding or deleting one, and sets the asset's modification date to the time of the change.
- **The app's Deletion**, run on 2026-12-04 on the simulator iPhone 17 under iOS 26.3.1, with Xcode 27.2, from the app with full Access, while building the tests that delete Photos of the Seed (`RealLibraryTests`): one `performChanges` block with `PHAssetChangeRequest.deleteAssets` of two Photos raises one alert, which names “Photo Cleaner” and asks to delete "2 photos". "Delete" returns without an error, and the Photos go to Recently Deleted, out of every fetch, also one with `includeHiddenAssets` and `includeAllBurstAssets`. "Don’t Allow" throws `PHPhotosError` with the code `userCancelled`, 3072, and deletes nothing. The Seed's removal afterwards, by the `PHAsset`s it fetched before, those two among them, asks once and returns without an error; whether it removed those two from Recently Deleted was not looked at.
- **Thumbnails of Photos at the edge**: `requestImage` with `.highQualityFormat`, `.exact` and `.aspectFit` into 512 × 512 delivered 1179 × 2556 as 236 × 512, 513 × 385 as 512 × 384, 512 × 384 and 511 × 383 at their own size, and 300 × 200 too: PhotoKit never scales a Photo up.
- **A handler isolated to the main actor, off the main thread**: a subclass of `PHImageManager` that calls each result handler on a queue of its own crashed the app where the handler was formed in a `@MainActor` function, and ran it where it was formed in a nonisolated one. So did the Readout's UI test, with the PhotoKit adapter's request made `@MainActor` for one run: the app crashed.

## SwiftData under `swift test`: works

Run: a `@Model` with a unique attribute, an in-memory `ModelContainer`, insert, save and a fetch with `#Predicate` pass on the Mac in a plain package test, without an app, and in the simulator too.
