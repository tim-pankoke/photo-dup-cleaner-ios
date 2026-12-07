# photo-dup-cleaner-ios

"Photo Cleaner", an iOS app that finds duplicate photos in a person's photo library and helps clean them up. What it does is decided in its specs, through `/feature`; spec 0001, Scan and Clusters, is being built ticket by ticket.

The repo is public. Write code, docs, issues, PRs and commit messages for the public.

## Docs

- `GLOSSARY.md`: the app's language, once its first term is settled. Use its terms in code, tests, issues and PRs.
- `docs/adr/`: decisions that are hard to reverse.
- `docs/specs/`: approved specs, one per feature.
- `docs/grilling/`: the interview that produced each spec.
- `docs/research/`: sourced facts. Check here before searching the web again.
- `docs/setup.md`: the steps only the User can do, and what is not set up yet.
- `docs/agents/`: the pipeline, and how agents use the issue tracker, the triage labels and the domain docs.

## Commands

The toolchain is Xcode alone, in the version `.xcode-version` pins, with jq and gh for the scripts. `make check` and `make e2e` fail on another Xcode and say which to select.

- `make check`: every static check and unit test: `swift format lint --strict` on `App/` and `Core/`, the no-network check and the check on changes (Conventions), `swift test` in `Core/` in debug and again in release, the build of the app and its UI tests for the simulator with warnings as errors, and the `*_test.sh` in `.github/scripts/`. It needs no simulator device.
- `make e2e`: the UI tests in `App/PhotoDupCleanerUITests/`, on the simulator `DEVICE` (default `iPhone 17`) at the newest iOS it is installed with. A full run tests on `WORKERS` (default 4) clones of it at once, each with a share of the test classes, which xcodebuild makes, boots and removes: it takes about a third of the time on `DEVICE` alone. A run with `ONLY`, or with `WORKERS=1`, tests on `DEVICE` itself, which `.github/scripts/boot-simulator.sh` boots, and waits for, after the build: the first test would otherwise launch the app on a device still starting up, and time out. A failed test runs once more (`-retry-tests-on-failure`), and passes when its retry does, so a test that fails now and then on CI's simulator does not fail the run. After the run, `.github/scripts/retried-tests.sh` names each test that passed only on its retry: it depends on timing, the date or the order of the tests, a bug in the test to fix at its source. Each screenshot a test keeps with `screenshot("<name>")` in its last attempt lands in `artifacts/e2e/<name>.png`, and CI shows them in the PR. `SCREENSHOTS=<dir>` puts them elsewhere, `ONLY=PhotoDupCleanerUITests/<class>[/<method>]` runs only those tests, and `BUILD_DIR=<dir>` keeps a second run at the same time apart. A full run that passes in a worktree with no change that git sees is kept for its commit, and `REUSE=1` hands over its screenshots, and the tests that passed only on their retry, in place of running the tests again on that commit (`.github/scripts/last-full-run.sh`); the simulator check of a ticket uses it.
- `make fmt`: formats every Swift file with `swift format`.
- `make build`: builds the app for the simulator.
- `make run`: builds the app, and installs and launches it on the device `make e2e` tests on, booted the same way.
- `make deps`: switches on the git hooks in `.githooks/`. Every target above runs it.

## Code layout

- `Core/`: the Swift package `PhotoDupCleanerCore`, which holds the app's logic, with Swift Testing tests in `Tests/`. It builds for iOS and macOS, so `swift test` runs it on the Mac without a simulator (ADR 0002).
- The Stand-ins and the Fixtures (ADR 0003) live in `Core/Sources/PhotoDupCleanerCore/StandIns/`, inside `#if DEBUG`, and so does every test that uses them, since `make check` also runs the tests in release, where they do not exist; `ReleaseBuildTests.swift`, which holds the tests of release builds, uses `Support/StripedLibrary.swift` in their place. A UI test chooses them with the launch arguments `--stand-ins <fixture>`, `--access <access>`, `--hold-after <n>`, `--reading-pace <seconds>`, `--original-pace <seconds>`, `--continued-task <answer>`, `--deletion <deletion>`, `--stand-in-analyzer`, `--empty-store`, `--store-of-spec-0001` and `--reduce-motion`, which `Launch` reads and release builds ignore; `--reduce-motion` has the screens move as under iOS's Reduce Motion, which XCTest cannot turn on. The Stand-ins refuse the continued task of a Scan, as the simulator refuses iOS's, unless `--continued-task runs`: the Scan then goes on while another app is in front, for as long as UIKit grants the app in the background. On the Stand-ins, the app presents their own alert, picker and page of the app in Settings for Access over the library that `Launch` hands it, and their own question before a Deletion, in place of iOS's, which show the real library alone (`App/PhotoDupCleaner/StandInAccessDialogs.swift` and `StandInQuestionToDelete.swift`, also inside `#if DEBUG`).
- Without a launch argument, the app runs on the real library through the PhotoKit adapter (`App/PhotoDupCleaner/PhotoKitLibrary.swift`), with the Vision analyzer and its store on disk, and submits the continued task of a Scan to iOS through `App/PhotoDupCleaner/BackgroundTasksScheduler.swift`. `--stand-in-analyzer` puts the Stand-in analyzer beside the real library, with a store in memory: the smoke test in `App/PhotoDupCleanerUITests/RealLibraryTests.swift` runs so on the simulator's own library, and so do the tests there that the app changes nothing in it, and that a Deletion deletes Photos of the Seed alone, or nothing where the User answers "Don’t Allow", on the app's tabs that the Readout opens; each answers iOS's own alert through Springboard.
- `App/`: the Xcode project. `PhotoDupCleaner/` is the app target: SwiftUI views and what binds them to the package. `PhotoDupCleanerUITests/` holds the XCUITests and `Screenshot.swift`. Both folders are synchronized with their targets, so a new file needs no change to `project.pbxproj`, which was written by hand and lists no source file. The shared scheme `PhotoDupCleaner` builds the app and tests the UI tests. The app's icon is the Icon Composer document `PhotoDupCleaner/AppIcon.icon`, generated by code from shapes. Its colors are those of the asset catalog `PhotoDupCleaner/Colors.xcassets`, each in light and in dark, of which accent is the app's accent color by the build setting `ASSETCATALOG_COMPILER_GLOBAL_ACCENT_COLOR_NAME`; `PhotoDupCleaner/TheAppsLook.swift` holds the rest of its look (spec 0006): each fill with the label on it, which a button filled with a prominent style takes through `buttonStyle(_:filledWith:)`, as `colors_test.sh` checks, and the Done swipe through `FilledSwipeAction`; the danger red of the destructive controls it draws in a list; and the titles in the rounded design, which the app's delegate sets as UIKit launches it. `PhotoDupCleaner/Celebration.swift` draws a Celebration: its burst in the yellow of the catalog's celebration, the same in light and dark, around a disc with its checkmark, which plays once where it is due and shows still otherwise and under Reduce Motion, and its count in large rounded numbers. "All groups reviewed" on the Similar Photos tab is the Celebration of the last review, whose burst plays once, right after the review that starts it, where the Library Model has it due (`LibraryModel.burstOfTheLastReviewIsDue`). What a Deletion that deleted Photos came to is the Celebration of a Deletion, whose burst plays once as the result shows, with a success haptic, while "Could Not Delete" gives an error haptic, and its other results show no Celebration (`PhotoDupCleaner/DeletionView.swift`).
- `.github/workflows/`: CI and Dependabot's auto-merge. `.github/scripts/`: the scripts CI, the pipeline, the Makefile and the git hooks in `.githooks/` run, each with a `*_test.sh`, and the `*_test.sh` with no script beside them, which check the repo itself: the workflows' pinned Actions, the project's build settings and docs for building to the iPhone, the Info.plist keys and the link to PhotosUI that the app's Access to the photo library needs, the identifiers of the continued task of a Scan that the Info.plist permits, with no background mode and no request of the GPU, the app's name and icon, and its colors: each value of spec 0006 in light and in dark, the accent by build setting, their contrast, and the label on its fill of each button filled with a prominent style.
- `.claude/`: the pipeline's skills, agents and the `ship-tickets` workflow.
- `artifacts/` and `.build/`: screenshots, and the builds and result bundles. Both are ignored by git.

## Conventions

- Swift 6 language mode with strict concurrency, warnings as errors, iOS 26.0 as the minimum. `swift format` with its default style is the formatter and the linter.
- Unit tests use Swift Testing; UI tests use XCTest, which XCUITest requires. Every acceptance criterion with a surface on the screen has a UI test that keeps a screenshot (`docs/agents/pipeline.md`, Verify).
- No third-party package without a decision in a spec.
- The app opens no network connection of its own (spec 0001, No network). iOS itself may fetch a Photo's thumbnail or original from iCloud Photos when the app asks PhotoKit for one. `make check` runs `.github/scripts/check-no-network.sh`, which fails when the Swift code in `App/` or `Core/` uses one of the ways to open a connection in its table, and names the file, the line and what it found. A mention in a comment does not count. It knows only the ways that its table lists, and its header names some it misses: a green check shows that the code uses none of those ways, and the rule still holds for every other.
- The app changes nothing in the photo library but deleting the Photos the User confirmed (spec 0002, user story 63): `LibraryModel.delete()` alone asks for it, behind the review, the summary and iOS's own question, through the one deletion request in the PhotoKit adapter. Only builds for the simulator may change a library otherwise, the simulator's own, as the Readout adds the Seed to it and removes it: so the Readout, its Seed and what only they use are inside `#if DEBUG && targetEnvironment(simulator)`. `#if DEBUG` alone is not enough, as the User's iPhone runs a debug build. `make check` runs the check on changes, `.github/scripts/check-changes.sh`, which fails when the Swift code in `App/` or `Core/` uses one of the ways to change the library in its table outside code that builds for the simulator alone compile, but for the one deletion request in the PhotoKit adapter, and names the file, the line and what it found: a Deletion anywhere else fails it, and so does a second one in the adapter. It knows only the ways that its table lists, and its header names one it misses; `RealLibraryTests` checks in the simulator that what the User does in the app leaves the library as it was, but for a Deletion, and that a Deletion deletes the Photos chosen and nothing else.
- Conventional Commits, one subject line per commit. Commit messages and PR bodies end with their own content: no Co-Authored-By trailer, no "Generated with Claude Code" footer. The `commit-msg` hook in `.githooks/` strips every `Co-Authored-By` and `Claude-Session` trailer from a commit's message, and the blank lines they leave at its end. `.github/scripts/install-hooks.sh` switches it on: it sets `core.hooksPath` to `.githooks` in the repo's config, which every worktree shares. `make deps` runs it, and so does every other make target.
- One branch `ticket/<issue>-<slug>` and one PR per ticket into `main`, squash-merged; the PR body says `Closes #<issue>`.
- `main` is the only long-lived branch, and a release is a tag on it, which only the User pushes (ADR 0001). GitHub protects it: a PR with `make check` and `make e2e` green, no force push. For now CI skips its `make e2e` job (`if: false` in `.github/workflows/ci.yml`), whose check then counts as passed, so on CI only `make check` tests a PR. Never push to `main` directly.
- Code, comments, docs, issues, PRs and commits are in English, and so is the app's text until a spec decides its languages.
- The display name is "Photo Cleaner", and every text that the User sees names the app so. The Swift code of the app writes the name out nowhere: it reads `Bundle.main.displayName` (`App/PhotoDupCleaner/InfoPlist.swift`), from the build setting. The target, the module and the repo keep the older name, and so does the bundle ID, `de.tim-pankoke.PhotoDupCleaner`. The project sets no development team, since the simulator needs none. To build to the iPhone, the User sets theirs in `App/Local.xcconfig`, which git ignores and `App/Project.xcconfig` includes where it exists; signing for a release is not set up yet (`docs/setup.md`).

## Data and secrets

- No photo from anyone's library enters the repo, its history, its issues or its PRs, as a fixture, a screenshot or an attachment. A fixture image is generated by code or in the public domain, and its file or its test says which.
- Screenshots come only from a simulator that holds what the tests seeded and the six stock photos of a new simulator, never from a device. `RealLibraryTests` checks that the library holds those six alone before the app reads it.
- The stock photos are Apple's, and stay out of what CI publishes too. A failed `make e2e` keeps its result bundle, with the screen recording of each failed attempt, only when every test that failed an attempt, even one whose retry passed, is of a class on the list of Stand-in classes in `.github/scripts/keep-e2e-failures.sh`; otherwise it keeps the failures as text alone. A new UI test class that launches the app through `XCUIApplication.onStandIns` alone goes on that list.
- No secret, signing certificate, provisioning profile or App Store Connect key in the repo.
- No personal data in fixtures, logs, issues or PRs. Tests use invented names and addresses at `example.com`.

## Pipeline

Requirements reach code through `/feature` (grill → spec → tickets) and `/ship-spec` (tickets → reviewed, simulator-verified PRs into `main`, each merged once the merge gate `.github/scripts/merge-ticket-pr.sh` passes it). Agents merge ticket PRs through that gate only; the User merges every other PR and makes every release. Stages and gates: `docs/agents/pipeline.md`.

## Agent skills

### Issue tracker

GitHub Issues on `tim-pankoke/photo-dup-cleaner-ios`. A spec is a file in `docs/specs/` plus a tracking issue; its tickets are sub-issues. See `docs/agents/issue-tracker.md`.

### Triage labels

The default triage labels plus `spec`, `in-progress` and `needs-human`. See `docs/agents/triage-labels.md`.

### Domain docs

Single-context: `GLOSSARY.md` is the project's language, and `docs/adr/` holds the decisions. See `docs/agents/domain.md`.
