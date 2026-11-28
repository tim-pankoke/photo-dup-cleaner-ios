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

## Vision in the simulator: unusable for these three requests

Run, in a package test and inside an app.

- By default, feature print and aesthetics fail with "Failed to create espresso context.", and face capture quality with "Could not create inference context".
- Forced onto the CPU they return without an error, and the results do not depend on the image: every feature print is the same vector, every `overallScore` is -0.92, every face quality 1.0. **A test that only checks for an error passes on wrong data.**
- Other requests work there (`RecognizeTextRequest`, `DetectRectanglesRequest`), so the image reaches Vision.

Real values for these requests come only from the Mac or a device.

## The simulator's photo library: seeding and fetching work, the access grant by command does not

Run, on a simulator made for it, with an app and XCUITests.

- **Seeding**: `xcrun simctl addmedia <device> <files>` adds PNG, JPEG and HEIC, with file name and pixel size kept. The same file added twice makes two photos.
- **A new or erased simulator holds six stock photos** already.
- **The creation date** is the EXIF `DateTimeOriginal`, read as local time, for JPEG and HEIC, and the file's modification time where there is none.
- **Access**: `simctl privacy grant photos-add` works. `simctl privacy grant photos` exits 0 and grants nothing for reading: the status stays `notDetermined` and the alert appears. A UI test taps the alert through springboard: `XCUIApplication(bundleIdentifier: "com.apple.springboard").alerts.firstMatch.buttons["Allow Full Access"]`. The grant lasts until the simulator is erased.
- **Fetching**: once allowed, `PHAsset.fetchAssets(with: .image, options:)` returns the photos with their dates.
- **Deleting**: `PHAssetChangeRequest.deleteAssets` raises the system's alert, "Allow … to delete N photos?", with "Don’t Allow" and "Delete". A UI test taps it through springboard, and the photos are gone about 2 s later. What "Don’t Allow" returns was not run.
- **A Swift 6 trap**: `performChanges { … }` called from a `@MainActor` method crashes, since the closure inherits the main actor and runs on PhotoKit's queue. The closure is built in a `nonisolated` function.
- **Resetting**: deleting through PhotoKit takes about 2 s and removes the stock photos too. `simctl erase` with a new boot takes about 30 s, and removes the app and its grants.

## SwiftData under `swift test`: works

Run: a `@Model` with a unique attribute, an in-memory `ModelContainer`, insert, save and a fetch with `#Predicate` pass on the Mac in a plain package test, without an app, and in the simulator too.
