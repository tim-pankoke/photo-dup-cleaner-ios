# Scanning in the background, and deleting Photos

What iOS offers for a Scan that goes on once the User leaves the app, and for deleting Photos. Read on 2026-12-02, not run: the headers of the iOS 27.2 SDK in Xcode 27.2, and Apple's documentation and developer forums. Each line says where it comes from. A developer's report is marked as one: Apple has not confirmed it.

## Continuing a Scan in the background: `BGContinuedProcessingTask`, iOS 26 and later

- **What it is**: a task "meant to perform processing on behalf of a user initiated request", which goes on when the User leaves the app (`BGTask.h`, `BGTaskRequest.h`).
- **How it starts**: in the foreground, and "only in response to someone's action, such as tapping a button" ([Apple's guide][guide]). So a Scan that the User started with a tap may use it, and one the app starts by itself may not.
- **What the User sees**: a Live Activity that iOS draws from the task's title, subtitle and progress. The User can cancel the task there ([guide][guide]). The app can change the title and the subtitle while it runs (`BGTask.h`).
- **When it ends early**:
  - It must report progress. Tasks that appear stalled may be ended (`BGTask.h`). Apple publishes no limit; an Apple engineer believes it is about 30 seconds ([thread 805554][expiring]).
  - iOS may end it when resources run short, those with the least progress first ([guide][guide]). Developers report ends after 30 to 60 minutes ([805554][expiring]).
  - The app learns of an end through its expiration handler, and cannot tell the User's cancel from iOS's end ([805554][expiring]).
  - When the User closes the app in the app switcher, iOS cancels the task and tells the app nothing ([guide][guide]).
- **Vision in the background**: the guide names Vision among the work such a task can do on the CPU. Background use of the GPU needs an entitlement, and an Apple engineer says that it is not available on the iPhone ([807957][slow]). A developer reports that Core ML work ran 4 to 5 times slower in the background than in the foreground, with thumbnails loaded through PhotoKit as a Scan loads them. Apple has not confirmed the cause ([807957][slow]).
- **Not stated anywhere read**: whether the task runs, and the photo library can be read, while the iPhone is locked; and whether a Personal Team can build an app that uses it. Both are for the User's checklist on the iPhone.
- **The simulator does not support background processing**: submitting a task there fails with `BGTaskSchedulerErrorCodeUnavailable` (`BGTaskScheduler.h`). So no UI test can show it.
- **What the app declares**: the task's identifier, prefixed with the bundle ID, in `BGTaskSchedulerPermittedIdentifiers` (`BGTaskScheduler.h`, `BGTaskRequest.h`).

The other way, `BGProcessingTask`, needs no tap. iOS runs it only while the iPhone is idle, when it chooses, and ends it once the User uses the iPhone (`BGTask.h`).

## Deleting Photos

- **How**: `PHAssetChangeRequest.deleteAssets` in a block of changes. iOS asks the User each time. In the simulator, a UI test can answer (`vision-photokit-swiftdata-in-tests.md`). Apple advises to combine changes into one block, so one block for everything the User deletes at once means one alert.
- **Where they go**: Recently Deleted, as the simulator showed (`vision-photokit-swiftdata-in-tests.md`).
- **When the User declines**: `PHPhotosErrorUserCancelled`, 3072 (`PHError.h`), by a developer's report, and so it was in the simulator under iOS 26.3.1, where the app's deletion ran (`vision-photokit-swiftdata-in-tests.md`).
- **A known fault**: developers report, on iOS 18.5 to 27.0, that deleting 48 MP ProRAW Photos sometimes shows no alert and never calls back, and that every later change then waits until the app is launched again. Apple knows of it (FB18720533), and fixed one case of it, deletion shortly after capture, in a beta of iOS 27 ([806349][never-called], [840122][proraw]).
- **How much space a Photo takes**: `PHAssetResource.dataSize`, in bytes, new in iOS 27, which Swift sees as `Int?`. It may be unknown, "until a resource has finished being generated or processed and some resources never report one" (`PHAssetResource.h`, the Swift interface of Photos). In iOS 26 there is no public way to ask without loading the Photo's data (`PHAssetResource.h`). Not run: no simulator with iOS 27 was installed when the app came to read it.

[guide]: https://developer.apple.com/documentation/backgroundtasks/performing-long-running-tasks-on-ios-and-ipados
[expiring]: https://developer.apple.com/forums/thread/805554
[slow]: https://developer.apple.com/forums/thread/807957
[never-called]: https://developer.apple.com/forums/thread/806349
[proraw]: https://developer.apple.com/forums/thread/840122
