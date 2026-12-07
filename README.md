# photo-dup-cleaner-ios

Photo Cleaner, an iOS app that finds very similar photos in your photo library and helps you keep the best and delete the rest.

## What it does

Photo Cleaner scans the photo library on your iPhone and groups its very similar Photos into Photo Groups, in each of which every Photo is similar to every other: copies of one Photo, however far apart in time they were saved, such as a Photo saved again from a messenger, and the shots of a series of one moment, taken within 2 minutes of each other, of which one would do. The list shows each Photo Group with the day of its newest Photo, and each one its Photos newest first, with when each was taken and its resolution. A Scan analyzes each Photo on a small thumbnail with Apple's Vision framework, and keeps what it found, so that the next Scan analyzes only the Photos added or edited since.

Before the first Scan, the app says what it does, and "Find Similar Photos" starts one. A Scan you start so goes on when you leave the app, in a continued task that iOS runs, with its progress in a Live Activity, where you can cancel it as you can in the app. Where iOS refuses that task, the Scan pauses as you leave the app. A Scan that paused or that iOS ended resumes where it stopped when you open the app, and so does one you cancelled in the Live Activity, since iOS does not tell the app; one you cancelled in the app waits until you tap "Find Similar Photos" again, and then continues where it stopped. Each time the app opens, the Photo Groups it found before show at once while it checks the library for changes: it drops the Photos that are gone, and, once a Scan was complete, analyzes the Photos added or edited since by itself. While it checks, and while a Scan runs, the lists scroll, and you can open and review the Photo Groups, on a library of thousands of photos as on a small one.

For each Photo Group, the app suggests the Photos to keep, its Keepers: every favorite, or, where there is none, the Photo it ranks first. Edited Photos rank ahead of the others, and within each, a score of face quality, sharpness, aesthetics and pixel count decides. The Keep mark on a Photo keeps it or stops keeping it, but a favorite always stays, and so does at least one Photo of each Photo Group; the app remembers your choice across launches and Scans. Done confirms the Keepers of a Photo Group, and Keep All keeps all its Photos; either opens the next Photo Group to review. A tap on a Photo shows it full-screen, where a swipe shows the next or the previous Photo of its Photo Group, and Keep can be set too.

Two tabs hold the Photo Groups: Similar Photos those to review, and Reviewed the reviewed ones, until you change one, or its Photos change, which brings it back for review. Under its title, each tab says how many Photo Groups it lists, such as "12 groups to review" or "3 groups", and nothing where it lists none. The Similar Photos tab lists them newest first, or, as you choose in its menu "Sort By", with the most Photos first, so that a large library's largest groups come first; the app keeps that order across launches, and Done and Keep All open the next Photo Group in it. A swipe on a row of that tab reviews its Photo Group without opening it: to the left for Done, to the right for Keep All. The Reviewed tab lists its Photo Groups newest first; a reviewed one opens from there, where Done and Keep All return to its list.

The Settings hold "How similar", a slider from stricter to looser without a number, which sets how close two Photos must be to count as similar, and a switch that includes screenshots; under Advanced, the weights of the score and whether edited Photos rank first. The Photo Groups change at once as the slider moves, every setting is kept across launches, and "Reset to Defaults" returns them all to their defaults.

Everything runs on the iPhone. The app opens no network connection of its own: only iOS may fetch a Photo from iCloud Photos when the app asks for one. It changes nothing in the library but deleting the Photos you do not keep: the Delete button, pinned at the bottom of the Reviewed tab, deletes those of the Photo Groups you reviewed, after a summary of how many go and how many stay, and, from iOS 27 on, about how much space they free. Right before, the app reads those Photos again, and a Photo Group whose Photos changed since you reviewed it goes back for review. iOS then asks you once, for all of them, before it moves them to Recently Deleted in Photos.

The app has a look of its own, in light and in dark: its own blue for what you can act on, red for deleting and resetting, and orange for a Photo Group that changed since your choice, each at a contrast of at least 4.5:1 on its background, and titles in the rounded design of the system font. The Keep mark of a Photo you keep is a checkmark in a green circle, which pops, with a light haptic, as you tap it. A review answers with a haptic, and the next Photo Group slides in. Two Celebrations, a yellow burst with a count in large numbers, mark the end of the chore: right after you review the last Photo Group to review, with how many groups the Reviewed tab lists, and when a Deletion deleted Photos, with how many it deleted. All of it follows Reduce Motion, Dynamic Type and iOS's setting for haptics. `docs/specs/` holds what each spec decided.

## Development

You need Xcode in the version `.xcode-version` names, and `jq`.

| Command      | Does                                                                                                                                      |
| ------------ | ----------------------------------------------------------------------------------------------------------------------------------------- |
| `make check` | the format lint, the no-network check and the check on changes, the unit tests, the app's build with warnings as errors, the script tests |
| `make e2e`   | the UI tests on an iPhone simulator; their screenshots land in `artifacts/e2e/`                                                           |
| `make run`   | builds the app and launches it on the simulator                                                                                           |
| `make fmt`   | formats the Swift code                                                                                                                    |

The app's logic is the Swift package in `Core/`, whose tests run on the Mac, with real Vision on generated images. `App/` holds the Xcode project with the SwiftUI app, its adapters to the photo library and to iOS's scheduler of continued tasks, and its UI tests, which run on Stand-ins for the photo library, for Vision and for that scheduler. Open `App/PhotoDupCleaner.xcodeproj` in Xcode.

## Running the app

**On your iPhone**: build it from Xcode with your own development team, which you set in `App/Local.xcconfig`. Git ignores that file, so your team ID stays out of the repo. `docs/setup.md` has the steps, and a checklist of what only an iPhone shows: a Scan of a real library, one that goes on in the background, and deleting for the first time.

**In the simulator**: `make run` launches the app on the simulator's own library. Vision gives no usable results in the simulator, so a Scan there finds nothing real, and the simulator refuses every continued task, so a Scan there pauses as you leave the app ([ADR 0003](docs/adr/0003-ui-tests-run-on-stand-ins-for-vision-and-the-photo-library.md)). A debug build runs on a Fixture instead, a library of generated Photos that the UI tests use too, such as `series`:

```sh
xcrun simctl launch --terminate-running-process booted de.tim-pankoke.PhotoDupCleaner --stand-ins series
```

## How the repo is worked on

A requirement becomes code through a pipeline of Claude Code skills and agents: an interview that settles the decisions, a spec, tickets, then one reviewed and simulator-verified pull request per ticket. `docs/agents/pipeline.md` describes it, and `CLAUDE.md` the conventions.

## License

No license: all rights reserved. You may read the code; it is not offered for reuse.
