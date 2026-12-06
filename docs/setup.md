# Setup and release

The steps only the User can do. Each says when it is due.

## 1. Branch protection and labels

Done with the repo's first commit: `main` is protected (a PR, with the checks `make check` and `make e2e` green, and no force push), and the labels of `docs/agents/triage-labels.md` exist.

When a CI job is renamed, the required checks in the repo's settings (Branches → `main`) need the new name, or no PR can merge.

## 2. Xcode

Install the Xcode that `.xcode-version` names, and an iOS simulator runtime with the device the Makefile's `DEVICE` names. To move to a newer Xcode, change `.xcode-version` in a PR, and with it `runs-on` in `.github/workflows/ci.yml` where the runner image no longer holds that version.

## 3. Building to the iPhone

Due whenever the User runs the app on their iPhone, first for the checklist of section 4. Agents never run the app on a device.

1. **The team**: create `App/Local.xcconfig` with one line, your team ID in place of the invented one:

   ```
   DEVELOPMENT_TEAM = A1B2C3D4E5
   ```

   Git ignores the file, and `App/Project.xcconfig` includes it where it exists, so the ID stays out of the public repo. The ID is the ten characters on developer.apple.com, under Account in the membership details; for a Personal Team, it is the Organizational Unit of your Apple Development certificate in Keychain Access. Leave the team in the target's Signing & Capabilities in Xcode as the file sets it: a team chosen there goes into `project.pbxproj`, and `make check` fails while that holds one.

2. **The iPhone**: connect it to the Mac by cable, unlock it, and trust the Mac when it asks. Turn on Developer Mode in Settings → Privacy & Security → Developer Mode; the iPhone restarts and asks to confirm. The switch shows once the iPhone has been connected to Xcode.

3. **The build**: open `App/PhotoDupCleaner.xcodeproj` in Xcode, signed in with the team's Apple ID (Xcode → Settings → Accounts). Choose the iPhone as the run destination in the toolbar, beside the scheme `PhotoDupCleaner`, and run (⌘R). Xcode signs automatically: it registers the iPhone and makes a provisioning profile for the team. Run builds Debug, and the scheme passes no launch argument, so the app reads the iPhone's library, not the Stand-ins. On the Home Screen, it is "Photo Cleaner".

4. **Trust**: at the first launch, if iOS says the developer is not trusted, trust them in Settings → General → VPN & Device Management, under your Apple ID's developer app, and launch again. A Personal Team's build runs for seven days, then needs another from Xcode.

## 4. Checking the app on the iPhone

Due once the tickets of spec 0001 are merged, and again once those of spec 0002 are, and item 15 once those of spec 0005 are, on a build of `main` (section 3). Nothing in the simulator analyzes real Photos (ADR 0003), or runs a Scan in the background, so these items wait for the User's iPhone and library; items 6, 11 and 12 to 14 hold what spec 0002 asks the User to check, and item 15 what no UI test has VoiceOver do of spec 0005. The findings go to `docs/research/calibration.md`: write what each item shows under its heading there, which says what to note with it. The grillings of later specs start from there.

1. **A full Scan**: scan the whole library, from the first launch. Note how long it takes, and that it ends without a crash.
2. **A cancel and a Scan that continues**: cancel a Scan midway, and start the next. It analyzes only the Photos the first had not reached.
3. **A second Scan**: scan the unchanged library again. Note how long it takes: seconds, not minutes.
4. **Known duplicates**: copies you know the library holds, such as a Photo saved again from a messenger, each land in one Photo Group, however far apart in time they were saved.
5. **Favorites kept**: every favorite in a Photo Group is a Keeper, and the app does not let you un-keep it.
6. **The thresholds and weights that fit**: on the Settings, find where "How similar" fits the library, and under Advanced the weights that fit it; since spec 0002, the time window of 2 minutes and the copies' 0.10 are fixed. "How similar" shows no number: it moves the similarity threshold from 0.10, at stricter, to 0.30, at looser, in steps of 0.01, and VoiceOver reads how far along it stands, as 40 % at its default of 0.18. Note where it stands, the weights' values, and the Photo Groups that led there, and whether the default of 0.18 fits under the rule of spec 0002, with how many Photo Groups. With those weights, note in how many of the Photo Groups you looked through the Suggestion's Keeper is the Photo you would keep, and in how many you chose another Keeper, and why.
7. **Chains**: Photo Groups whose first and last shots show different things. Note how often they occur among the Photo Groups. Since spec 0002, every Photo of a Photo Group is similar to every other, so that a chain splits: note whether one still shows.
8. **Access**: the two things about Access that the UI tests do not show, since on the Stand-ins the picker and the app's page in Settings are their own, and the simulator's Settings opens at its root whatever link it is given. With the app's Photos set to None in Settings → Apps → Photo Cleaner, "Open Settings" opens that page, and once you choose Full Access there, the app offers the Scan. With Limited Access, "Change Selected Photos" presents iOS's picker, and the next Scan counts the Photos selected there. Note what differs.
9. **What a Scan reads**: what the PhotoKit adapter hands a Scan of a real library, which the Readout shows in the simulator on the Seed alone. After a Scan, "n of m photos checked" counts as many Photos as the Photos app's library holds photos, without videos and hidden photos, and with a burst counted once. With "Optimize iPhone Storage" on, note how long the first Scan took, which fetches from iCloud what the iPhone lacks. Then, whether a Scan analyzes again Photos that were not edited: it analyzes again each Photo whose modification date changed, and iOS may change that date for more than an edit, such as for a favorite, which would slow the second Scan of item 3 and break the rule that a favorite set after a Scan needs no new analysis. After a Scan, select a few hundred Photos in the Photos app, favorite them, and scan again; a day later, with nothing changed, scan once more. Note for each Scan whether its progress counts up through those Photos one by one, as it does when it analyzes them, or ends at once.
10. **The full-screen view**: what only an Original that iOS fetches from iCloud Photos shows, since the Stand-ins only take their time to hand out theirs. With "Optimize iPhone Storage" on, tap a Photo of a Photo Group taken long ago, whose Original the iPhone more likely holds only in iCloud: the view shows its progress until the Photo comes, as sharp as the Photos app shows it. Note how long it took. Then, in Airplane Mode, tap another such Photo, or swipe to one: note whether the view says that the photo did not load, and how long it shows its progress first. Either way, closing it shows the Photo Group screen as it was.
11. **The Scan in the background**: what the simulator cannot show, since it refuses every continued task (`docs/research/background-scan-and-deletion.md`). Start a Scan with "Find Similar Photos", and switch to another app: a Live Activity shows "Looking through your photos" and "3,000 of 8,000", with its bar, and the Scan goes on. Its count includes the photos that could not be checked, as its bar does, so that it may run ahead of the app's "photos checked" by as many. Delete a photo in Photos while the Scan goes on, and return to the app: the Scan goes on, its count is of the library as it is now, and once it is complete, no group shows the photo. Note how long a Scan of the whole library takes with another app in front, and with the iPhone locked, against one in the foreground, and whether iOS ends it, and after how long: the Scan then resumes where it stopped once you open the app. Cancel one in the Live Activity: iOS does not tell the app that you cancelled it, so it too resumes once you open the app. Cancel one in the app: its Live Activity ends. Whether a build with a Personal Team runs it at all: where iOS refuses it, the Scan pauses as you leave the app, and continues on your return. Note what the Live Activity shows, and what differs.
12. **The first deletion**: what the UI tests do not show, since they delete Photos of the Seed alone, in the simulator. First check that the library is backed up, or that iCloud Photos holds it. Start with one Photo Group: review it with Done, and on the Reviewed tab tap the Delete button, which says "Delete 1 Photo" or more, and check the summary's numbers against the Photo Group. Confirm it: iOS asks once, with the number of photos, and once you allow it, the app says how many Photos it deleted, and the Photo Group is gone. In the Photos app, the deleted photos are in Recently Deleted, and the Keepers are where they were, with their favorites and edits. Then review several Photo Groups, some with Keep All, and delete them at once: iOS asks once for all of them. Note how long iOS took to ask, and whether it once did not ask, which the app says after 10 seconds; with iCloud Photos, whether the photos went to Recently Deleted on another device too, and after how long.
13. **The launch**: once a Scan was complete, close the app in the app switcher and open it again. Note how long it takes until the Photo Groups show, and until "Checking for changes…" ends: with the library unchanged, and after you added, edited and deleted a few photos in the Photos app; and how many Photos the library holds.
14. **The space a deletion frees**: what no simulator showed, since none with iOS 27 or later was installed for the ticket that added it. From iOS 27 on, the summary of a Deletion says "Frees about … once Recently Deleted is emptied", from the sizes PhotoKit reports of each photo's resources, or "at least" where it does not know some; before iOS 27, it says nothing of the space. Note what it says for one Photo Group and for several, and, after the Deletion of item 12 and once you emptied Recently Deleted, the storage free in Settings → General → iPhone Storage before and after, against it.
15. **VoiceOver on a row**: what no UI test has VoiceOver do, since XCTest cannot have it perform an action: `SwipeToReviewTests` (`App/PhotoDupCleanerUITests/SwipeToReviewTests.swift`) reads the actions a row offers VoiceOver, and performs none. With VoiceOver on, select a row of the Similar Photos tab and swipe up or down: VoiceOver offers "Done" and "Keep All" as the row's actions, as SwiftUI does for its swipe actions. A double tap on one reviews the Photo Group as the swipe does, and it shows on the Reviewed tab, whose rows offer neither. Note what VoiceOver reads for a row, and where an action is missing or named otherwise.

## 5. Releasing: not set up yet

A release will be a tag on `main` that the User pushes (ADR 0001). Everything behind it is open and gets a grilling session of its own, once there is an app to ship:

- the Apple Developer team, and how the app is signed;
- whether the bundle ID `de.tim-pankoke.PhotoDupCleaner` stays, which is final once the app is on App Store Connect;
- who archives and uploads to TestFlight: the User in Xcode, or CI;
- the version scheme behind `MARKETING_VERSION` and the build number.

Until then the project sets no development team: the User's own, in `App/Local.xcconfig`, serves only to build to the iPhone (section 3).
