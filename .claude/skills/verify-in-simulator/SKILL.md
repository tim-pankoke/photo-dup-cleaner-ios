---
name: verify-in-simulator
description: Check acceptance criteria on this app in the iOS simulator, each by the UI test that covers it and the screenshot it takes. Use when verifying a ticket, checking a UI change in the simulator, or taking screenshots of the app.
---

Checks of the app run as its own UI tests (XCUITest) in the simulator, never on a device and never with a person's photo library: the simulator holds what the tests seed and the six stock photos of a new simulator, which `RealLibraryTests` checks for before the app reads the library.

1. **Map.** For each criterion, find the UI test in `App/PhotoDupCleanerUITests/` that covers it, and the screenshot it keeps with `screenshot("<NN>-<slug>")`. Read the test: it covers the criterion only if it drives the app as a person would and asserts what the criterion's wording says.
   - A criterion with a surface on the screen and no such test is a `fail`: "no UI test covers it". You write no test yourself; the implementer does.
   - A criterion without a surface on the screen, such as a rule of the logic in `Core/`, is `not-applicable`, naming the unit test that covers it. One that no test covers is a `fail`.

   Done when every criterion has its test, or its result.

2. **Run.** `make e2e REUSE=1 SCREENSHOTS=<absolute screenshot folder>`, the folder you were given (default `artifacts/verify/<topic>/` of the worktree). It builds the app, runs every UI test on clones of the simulator the Makefile names, and exports each screenshot as `<name>.png`. With `REUSE=1`, where the last full run in the worktree passed on the commit it is at now, with no change since, it hands over that run's screenshots and the tests that passed only on their retry instead, and says so: the code is the same, so a second run would show the same. Where it says it runs the UI tests, it runs them. To run only some, add `ONLY=PhotoDupCleanerUITests/<class>[/<method>]`. When your prompt names a simulator, add `DEVICE='<that simulator>'`: another run may be using the default one. A run in another worktree has its own builds; one at the same time in the same worktree needs its own `BUILD_DIR`.

   When the run fails before any test, read the build's errors: that is "the check could not run", to report as such. A failed test runs once more, and only its last attempt counts. A test that failed both attempts fails the criteria it covers, and the screenshots its last attempt took before failing are still exported. A test the run names under "passed only on its retry" passed: grade its criteria by its screenshots, and name the test in your note as one that fails some of the time. The result bundle `.build/e2e.xcresult` holds each failure's log.

   Done when the run has ended and the folder holds the screenshots.

3. **Judge.** Open every screenshot with the Read tool and grade it against the wording of its criterion. What the code or the test intends does not count: a test that passes over a screen that does not show what the criterion says is a `fail`.
   - `pass` or `fail`, with the screenshot as evidence.
   - Text cut off, overlapping or unreadable on the screen is a `fail` of its criterion; any other visible flaw goes into the note.

   Done when every criterion has a result, evidence and a one-line note.

4. **Leave the simulator.** Once you are done, shut down the simulator you ran on, so that the next run boots a clean one: `xcrun simctl shutdown <UDID>`, with the UDID `xcrun simctl list devices booted` shows for its name. Never `xcrun simctl shutdown all`, which would stop another run's simulator.

   Done when `xcrun simctl list devices booted` no longer lists yours.
