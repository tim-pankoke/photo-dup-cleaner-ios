# UI tests run on stand-ins for Vision and the photo library

The three Vision requests the app relies on (feature print, aesthetics, face capture quality) do not work in the iOS simulator: by default they fail, and forced onto the CPU they return results that do not depend on the image, so that every feature print is the same and every distance 0 (`docs/research/vision-photokit-swiftdata-in-tests.md`). So the real analyzer lives in `Core/` and is tested by `swift test` on the Mac, on generated images, where Vision returns real values. The UI tests in the simulator run on two stand-ins that only debug builds contain and a launch argument switches on: an analyzer that derives a fingerprint from the pixels, so that generated copies really cluster, and an in-memory library of generated images. Four UI tests read the simulator's real photo library through the real PhotoKit adapter, and answer iOS's own alert for Access: the smoke test, which analyzes with the stand-in analyzer, the app as it runs without a launch argument, on Vision, iOS's alert denied, and the Readout, a screen of debug builds that adds the Seed to the library through PhotoKit, lists what the adapter hands out of it and of the stock photos, and removes it again. The Seed is Photos generated in code, and a video, of each kind the stock photos lack, such as a hidden Photo, a burst or a screenshot. Each test checks that the library holds only the six stock photos of a new simulator before the app reads it. What only real photos can show, such as whether known duplicates are found, the User checks on the phone (`docs/setup.md`).

The analyzer uses Vision's Swift API of iOS 18 and later, not the older `VN…` classes. Its results are `Sendable` and `Codable`, as Swift 6's strict concurrency and the stored Analyses want, and its `distance(to:)` is the square of the older API's distance. Every threshold the app stores or a spec names is on that squared scale. The two APIs cannot be mixed: comparing a feature print of one with a feature print of the other throws.

## Considered Options

- **UI tests on the simulator's real library, seeded with `simctl addmedia`**: rejected as the default. Read access cannot be granted by command on iOS 26, a clean library takes an erase and a 30-second boot, and the analysis would still need the stand-in.
- **UI tests on a device**: rejected. Agents never run the app on a device, and CI has none.

## Consequences

- A change to the real analyzer is proven only by `swift test` on the Mac. A UI test that passes says nothing about Vision.
- iOS's alert for Access shows photos of the library, and one left unanswered outlives the app, into every later test and run on the simulator. So each test of the real library answers it once it is done, and no UI test keeps a screenshot while iOS shows an alert.
- A run that stops while the library holds the Seed, as by a crash, leaves it there, and fails every later test of the real library until the simulator is erased: PhotoKit hands out no hidden Photo, so nothing else removes the Seed's hidden Photo.
- Switching the Vision API, or a new revision of its feature print, makes every stored Analysis and every calibrated threshold invalid: the Analyses must be made again, and the thresholds found again.
