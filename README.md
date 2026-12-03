# photo-dup-cleaner-ios

Photo Cleaner, an iOS app that finds duplicate photos in your photo library and helps you clean them up.

## What it does

Photo Cleaner scans the photo library on your iPhone and groups its Photos into Photo Groups of two tiers: Duplicate, copies of one Photo however far apart in time they were saved, such as a Photo saved again from a messenger; and Similar, the shots of a series of one moment, of which one would do. A Scan analyzes each Photo on a small thumbnail with Apple's Vision framework, and keeps what it found, so that the next Scan analyzes only the Photos added or edited since. It can be cancelled at any time, and the next one continues where it stopped.

For each Photo Group, the app suggests the Photos to keep, its Keepers: every favorite, or, where there is none, the Photo it ranks first. Edited Photos rank ahead of the others, and within each, a score of face quality, sharpness, aesthetics and pixel count decides. A tap on a Photo keeps it or stops keeping it, and the app remembers your choice across launches and Scans. A long press shows a Photo full-screen.

The Calibration panel holds every setting: the Distances below which Photos count as Duplicate or Similar, the time window of a series, and the weights of the score. The Photo Groups change at once as a slider moves, and the panel lists the Near Misses, the pairs of Photos just too far apart to be Similar, so that you see what a looser threshold would add before you loosen it.

Everything runs on the iPhone. The app opens no network connection of its own: only iOS may fetch a Photo from iCloud Photos when the app asks for one. It reads the library and changes nothing in it, so trying it is safe. Deleting the Photos you do not keep comes with the next spec; `docs/specs/` holds what each spec decided.

## Development

You need Xcode in the version `.xcode-version` names, and `jq`.

| Command      | Does                                                                                                                       |
| ------------ | -------------------------------------------------------------------------------------------------------------------------- |
| `make check` | the format lint, the no-network and read-only checks, the unit tests, the app's build with warnings as errors, the script tests |
| `make e2e`   | the UI tests on an iPhone simulator; their screenshots land in `artifacts/e2e/`                                            |
| `make run`   | builds the app and launches it on the simulator                                                                            |
| `make fmt`   | formats the Swift code                                                                                                     |

The app's logic is the Swift package in `Core/`, whose tests run on the Mac, with real Vision on generated images. `App/` holds the Xcode project with the SwiftUI app, its adapter to the photo library, and its UI tests, which run on Stand-ins for the photo library and for Vision. Open `App/PhotoDupCleaner.xcodeproj` in Xcode.

## Running the app

**On your iPhone**: build it from Xcode with your own development team, which you set in `App/Local.xcconfig`. Git ignores that file, so your team ID stays out of the repo. `docs/setup.md` has the steps, and a checklist of what to try on a real library.

**In the simulator**: `make run` launches the app on the simulator's own library. Vision gives no usable results in the simulator, so a Scan there finds nothing real ([ADR 0003](docs/adr/0003-ui-tests-run-on-stand-ins-for-vision-and-the-photo-library.md)). A debug build runs on a Fixture instead, a library of generated Photos that the UI tests use too, such as `series`:

```sh
xcrun simctl launch --terminate-running-process booted de.tim-pankoke.PhotoDupCleaner --stand-ins series
```

## How the repo is worked on

A requirement becomes code through a pipeline of Claude Code skills and agents: an interview that settles the decisions, a spec, tickets, then one reviewed and simulator-verified pull request per ticket. `docs/agents/pipeline.md` describes it, and `CLAUDE.md` the conventions.

## License

No license: all rights reserved. You may read the code; it is not offered for reuse.
