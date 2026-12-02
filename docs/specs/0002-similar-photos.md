# Spec 0002: Similar Photos

## Problem Statement

The User takes 5 or 6 shots of one situation in a row and wants to keep the best. The app of spec 0001 finds such shots, but does not help to get rid of the rest:

- **It deletes nothing.** The User sees the Clusters and has to delete in the Photos app by hand.
- **Its groups are too loose.** At the default Similar threshold, and since Photos join through chains, a Cluster also holds Photos that are not really the same.
- **A Scan stops when the User leaves the app**, so a long Scan holds the iPhone hostage.
- **At launch it looks empty.** After a Scan, the next launch first shows "No Clusters Yet", until the app has grouped everything anew.
- **It speaks like a tool for its developer**: Clusters, Distances, scores, confidence, pairs and a Calibration panel. It also has no icon.

## Solution

The app, now named "Photo Cleaner" on the Home Screen, finds very similar photos, suggests the best of each group, and deletes the rest once the User has reviewed them.

- **Photo Groups** replace Clusters. Every Photo of a group is close to every other, and was taken within 2 minutes of another of them or is a copy of one. There are no tiers.
- **Review, then delete once.** The User confirms each group with Done or keeps it whole with Keep All. One button then deletes the rest of all reviewed groups, after a summary and with one question by iOS.
- **A Scan goes on in the background** once the User started it with a tap, with its progress in a Live Activity.
- **The groups are stored** and show at once at launch, while the app checks for changes in the library.
- **Plain screens and words**, two simple settings with the rest under Advanced, and an icon.

The decisions are in `docs/grilling/2026-12-02-deleting-duplicates.md`. What iOS offers for background work and deletion is in `docs/research/background-scan-and-deletion.md`.

## User Stories

### Finding similar photos

1. As the User, I want shots of one moment grouped only when each looks like every other, so that no group holds photos of different things.
2. As the User, I want only shots taken within 2 minutes of one another to join as shots of a moment, so that the same view a year apart is not called similar.
3. As the User, I want copies of one photo found whenever they were saved, such as one saved again from a messenger, so that they are cleaned up too.
4. As the User, I want copies and shots of a moment in one list, without tiers or a filter, so that I don't have to know the difference.
5. As the User, I want a stricter default than before, so that the groups are right without my adjusting anything.
6. As the User, I want each photo in one group at most, so that I decide about it once.

### Names and looks

7. As the User, I want the screens to say "Similar Photos" and "6 photos" rather than "Cluster", so that I understand them at once.
8. As the User, I want no distances, scores, confidence, ranks or pairs on the screens, so that the app does not feel technical.
9. As the User, I want plain words such as "Keep" and "photos", so that the app speaks like the rest of my iPhone.
10. As the User, I want an app icon, so that I find the app on the Home Screen.
11. As the User, I want the app to be named "Photo Cleaner" on the Home Screen and where iOS asks for Access, so that its name says what it does.
12. As the User, I want iOS's request for Access to say that the app looks for similar photos and that they never leave my device, so that I know why it asks.

### Launch and changes in the library

13. As the User, I want the groups found earlier shown as soon as the app opens, so that I can go on where I was.
14. As the User, I want to see that the app is still checking my library, so that I know that the list may change.
15. As the User, I want "No similar photos found" only once the app knows it, so that an empty screen never misleads me.
16. As the User before my first Scan, I want a screen that says what the app does, with a "Find Similar Photos" button, so that I know how to start.
17. As the User, I want the app to find new and edited photos by itself each time I open it, once I have run a first Scan, so that the list stays current.
18. As the User, I want photos I deleted in the Photos app to disappear from the groups when I open the app, so that I never act on photos that are gone.
19. As the User, I want to review groups while the check runs, so that I don't have to wait for it.

### Scanning in the background

20. As the User, I want a Scan I started to go on when I leave the app, so that I can use my iPhone meanwhile.
21. As the User, I want to see its progress without opening the app, so that I know how far it is.
22. As the User, I want to cancel it from there, so that I can stop it from anywhere.
23. As the User, I want nothing lost when iOS ends a Scan in the background, and the Scan to resume when I open the app, so that I don't start over.
24. As the User, I want the app to fall back to pausing the Scan where iOS refuses to run it in the background, so that a Scan still works.
25. As the User, I want a Scan I cancelled in the app to wait until I tap "Find Similar Photos", so that the app respects my choice.
26. As the User, I want "3,000 of 8,000 photos checked" during a Scan, and how many could not be checked, so that I know how complete the result is.

### Looking at a group

27. As the User, I want the groups sorted by their newest photo, newest first, so that recent situations come first.
28. As the User, I want the photos of a group sorted newest to oldest, so that they read in an order I expect.
29. As the User, I want each group in the list to show its date, its number of photos and its thumbnails, with the Keep mark on those that stay, so that I recognize it at a glance.
30. As the User, I want a group's photos shown large, each with its date, its resolution and a heart for a favorite, so that I can choose without numbers.
31. As the User, I want the photo the app suggests already marked Keep, so that accepting it costs me nothing.
32. As the User, I want to toggle Keep with a checkmark on each photo, so that I can keep another one or several.
33. As the User, I want a tap to open a photo full-screen and a swipe to show the next one, so that I can compare very similar shots.
34. As the User, I want to toggle Keep in the full-screen view too, so that I decide while I compare.
35. As the User, I want favorites always kept, and the app to say why I cannot unmark one, so that no favorite is deleted.
36. As the User, I want each group to keep at least one photo, so that I cannot delete a whole group by accident.

### Reviewing

37. As the User, I want "Done" to confirm a group's choice and open the next group to review, so that I get through many groups quickly.
38. As the User, I want "Keep All" to keep every photo of a group, so that I can move past a group I like as it is.
39. As the User, I want reviewed groups in a Reviewed section at the end of the list, so that I see what is left to do.
40. As the User, I want to reopen a reviewed group and change it, so that I can correct myself before deleting.
41. As the User, I want a reviewed group to come back for review when its photos change, so that nothing is decided without me.
42. As the User, I want my reviews kept across launches and Scans, so that I can review in several sittings.
43. As the User, I want to see when no group is left to review, so that I know I am done.

### Deleting

44. As the User, I want one button that says how many photos it deletes, so that I know what it does before I tap.
45. As the User, I want it to cover reviewed groups only, so that a photo I have not decided on is never deleted.
46. As the User, I want a summary first that says how many photos go and how many stay, so that I can check it.
47. As the User, I want the summary to say that the photos go to Recently Deleted, and with iCloud Photos from all my devices, so that I know the consequences.
48. As the User on iOS 27 or later, I want to see about how much space deleting frees, and that it is free once Recently Deleted is emptied, so that I know what I gain.
49. As the User, I want iOS to ask me once for all of them, so that I don't confirm every group.
50. As the User who declines iOS's question, I want nothing changed and my reviews kept, so that I can delete later.
51. As the User, I want the app to look at the library once more right before deleting, so that a photo I edited, favorited or deleted meanwhile sends its group back for review.
52. As the User, I want "Delete" to wait while the app checks for changes, so that it never acts on an outdated list.
53. As the User, I want to be told how many photos were deleted, and to see their groups gone, so that I know it worked.
54. As the User, I want to be told when deleting failed and why, so that I don't believe photos are gone that are not.
55. As the User, I want the app to say that it waits for iOS when the question does not appear, so that I know to launch it again.

### Settings

56. As the User, I want one slider "How similar", from stricter to looser without numbers, so that I can adjust the groups without knowing Distances.
57. As the User, I want the list to change as I move it, without a new Scan, so that I see its effect.
58. As the User, I want a switch to include screenshots, off by default, so that I can clean them up when I want.
59. As the User, I want the settings that find the best photo under "Advanced", so that they are there without crowding the screen.
60. As the User, I want "Reset to Defaults", so that I can undo all my changes to the settings.
61. As the User, I want my weights and switches of spec 0001 kept after the update, so that the best photo is found as before.
62. As the User, I want my earlier choices of Keepers kept after the update, where a group holds exactly the photos I chose among, so that I don't choose again.

### Privacy and safety

63. As the User, I want the app to change nothing in my library but delete the photos I confirmed, so that I can trust it with my library.
64. As the User, I want it to open no network connection of its own, as before, so that nothing leaves my iPhone.

### The User as developer

65. As the User, I want a checklist of what only my iPhone can show, so that I check the Scan in the background and the first deletion carefully.

## Implementation Decisions

### What this spec changes in spec 0001

- **Its user stories that no longer hold**: 12 (a Scan pauses in the background), 20 (the count of Photos fetched from iCloud), 27, 28 and 30 (tiers, the filter, the largest distance in the list), 36 to 38 (scores, confidence, pairs), 55, 57, 60, 61 and 64 (the sliders for both thresholds and the time window, Near Misses, the largest distance), and 66 (the app only reads).
- **Those that change**: 29 (the order of the list) becomes story 27 of this spec, 39 (full-screen with a long press) becomes 33, and 48 (a tap toggles a Keeper) becomes 32.
- **The rest stays**, in the new words, such as 10 (cancel a Scan) and 33 (partial results).

### Where the code lives

As in spec 0001 (ADR 0002): the logic in the package, and the PhotoKit adapter, iOS's background task and the screens in the app target. Screens decide nothing.

### Grouping

- **A link** joins two Photos closer than 0.10 (a copy), or closer than the similarity threshold and taken at most 120 seconds apart. A Distance at a threshold is not under it, as before.
- **Forming groups**: the links are gone through once, closest first, and of equals in creation order, then by identifier. A link merges the groups of its two Photos where every Photo of one is closer than the similarity threshold to every Photo of the other. Otherwise it joins nothing. A lone Photo forms no group. Groups only grow, so a link that joined nothing could not later.
- **The same input gives the same groups**, whatever the order it comes in.
- **Screenshots** take no part while their switch is off.
- **Gone**: the tiers, the filter, the neighbour limit of 20, the time window as a setting, Near Misses, the largest Distance and the chains.
- **Distances kept**: every pair of the library at most 0.30 apart, the loosest similarity threshold. A changed setting only filters them. The time limits of spec 0001 hold: under 10 seconds for 8,000 Analyses, and under 1 second after a changed setting, with the measured times in `docs/research/grouping-speed.md`.
- **Order**: the groups by the creation date of their newest Photo, newest first. The Photos of a group by creation date, newest first. Ties go by identifier.

### Suggestion and Decisions

- The ranking of spec 0001 stays as it is, with its weights, as do the rules on Keepers: every favorite, or else the first-ranked Photo. The confidence goes, since nothing shows or uses it.
- A Decision gains whether the User **reviewed** the group. Done stores the group's Keepers as a reviewed Decision, also where the User changed none. Keep All stores one whose Keepers are all its Photos.
- A reviewed Decision applies only while the group holds exactly its Photos, as every Decision does. Otherwise the group is to be reviewed again, with the app's Suggestion.
- **Toggling Keep** in a reviewed group makes it unreviewed until the next Done.
- Decisions of spec 0001 stay, unreviewed.

### The Library Model

It stays the one observable type that the screens bind to. It gains:

- **The stored Photo Groups**: after each grouping, the store keeps the groups with what the screens show of them: their Photos with dates, pixel sizes and statuses, their Keepers and their review. At launch they are published before anything else is read. The first launch after the update has none stored, and shows the indicator until the groups are formed from the stored Analyses.
- **The state of the library check**: checking or up to date. Opening the app, at launch and on each return to the foreground, always reads the library and drops Photos that are gone from the groups, without analyzing anything. Where the last Scan was complete, it then analyzes the new and edited Photos, as a Check.
- **The last Scan's outcome, stored**: none yet, complete, cancelled by the User, or unfinished because iOS or a pause ended it. A Scan that is unfinished resumes when the app opens. One the User cancelled does not, and no new Photo is analyzed until the User taps "Find Similar Photos".
- **Review**: confirm a group (Done), keep all of it (Keep All), reopen it, and the next group to review after a given one, or none.
- **Deletion**: what would be deleted (the Photos, how many stay, and the space it frees where known), and delete it. Its result is deleted, declined or failed, with the groups sent back for review.

### Deletion

- **What is deleted**: of each reviewed group, every Photo that is not a Keeper. A favorite is never among them.
- **Right before asking iOS**, the app reads the library's Photos again. A reviewed group is left out, and comes back for review, if one of its Photos is gone, was modified since the group was read, or became a favorite while it would be deleted. If nothing is left, the app says so and does not ask iOS.
- **One request** for all of it, so that iOS asks once.
- **After it**: the groups deleted from are gone, with the Analyses of the deleted Photos and the groups' Decisions. Where the User declined, nothing changes. Where it failed, the app shows iOS's reason, reads the library again, and changes nothing on its own account.
- **While it waits for iOS**, the screen says so, and after 10 seconds adds that the app may have to be launched again if no question appears. The app cannot end the request itself.
- **The adapter** deletes the Photos by their identifiers, in a block that is not isolated to the main actor (`docs/research/vision-photokit-swiftdata-in-tests.md`, a Swift 6 trap).
- **The photo library protocol** gains the deletion and the sizes of Photos. The sizes are optional: PhotoKit reports them from iOS 27 on, and may not know one. A Photo's size is the sum of its resources, such as the video of a Live Photo. The screen shows "about" the sum, "at least" where a size is unknown, and no size on iOS 26.
- **The read-only check** in `make check` becomes a check on changes: it still fails on every way to change the library, but for the one deletion request in the PhotoKit adapter. Its rule in `CLAUDE.md` and its tests change with it. A deletion anywhere else still fails it.

### The Scan in the background

- **Only a Scan the User started with a tap** runs on in the background. It is submitted to iOS as a continued processing task when it starts, with a title and a subtitle that follow the progress: "Looking through your photos", "3,000 of 8,000". The app reports progress as Photos complete, and fakes none. Where a Photo takes long, such as one fetched from iCloud on a slow connection, iOS may take the Scan for stalled and end the task, which pauses the Scan.
- **Where iOS refuses the task** or ends it, the Scan pauses as in spec 0001, after saving what it analyzed. iOS gives the app no way to tell the User's cancel in the Live Activity from its own end, so both count as unfinished, and the Scan resumes when the app opens. A resumed Scan runs only while the app is open, since no tap started it.
- **A Check** never runs in the background, keeps no screen awake, and pauses when the User leaves the app.
- **The GPU** is not requested, since iOS offers it to no iPhone in the background. Where Vision would need it, the analysis continues on what iOS allows, and may be slower.
- **Behind a protocol** of the package, with an adapter in the app target, so that tests can replace iOS.
- **What the app declares**: the task's identifier, prefixed with the bundle ID, in the permitted identifiers of its Info.plist, and no more background mode than the build and iOS require, which the ticket verifies on the SDK.
- **Cancel in the app** ends the task too.

### Settings

| Setting                       | Where    | Default | Range        |
| ----------------------------- | -------- | ------- | ------------ |
| How similar (the threshold)   | Settings | 0.18    | 0.10 to 0.30 |
| Include screenshots           | Settings | off     |              |
| Weight: face quality          | Advanced | 0.35    | 0 to 1       |
| Weight: sharpness             | Advanced | 0.25    | 0 to 1       |
| Weight: aesthetics            | Advanced | 0.25    | 0 to 1       |
| Weight: pixel count           | Advanced | 0.15    | 0 to 1       |
| Prefer edited photos          | Advanced | on      |              |

- The slider's end for "stricter" is 0.10 and for "looser" 0.30, without a number on it. The default was told by the User (`docs/research/calibration.md`). The range and the fixed values of 120 seconds and 0.10 are guesses.
- **Reset to Defaults** resets all of them at once, after a question.
- **The update**: the stored settings of spec 0001 keep their weights and switches. The Similar threshold starts at 0.18, and the Duplicate threshold and the time window are dropped.

### The screens

- **Similar Photos** (the start screen):
  - Before the first Scan: what the app does, and the button "Find Similar Photos".
  - Then the Scan's or the check's state, the groups to review, the Reviewed section, and the Delete button at the bottom with its count.
  - "No similar photos found" only after a complete Scan that found none, "Checking for changes…" while it is checking, and "All groups reviewed" when none is left.
  - Limited, denied and restricted Access as in spec 0001, in the new words.
- **A group**: its photos large, newest first, each with the Keep checkmark, its date, its resolution, and a heart where it is a favorite. "Done" and "Keep All" at the bottom. After Done or Keep All, the next group to review opens, or the list where none is left.
- **Full-screen**: the Original of a photo of the group, swiped to the next, with Keep and the progress of loading as before. A tap on a photo opens it. The long press goes.
- **The summary** of the deletion, with its confirm button and a cancel.
- **Settings**, with Advanced.
- **The words**: "photos", "Keep", "Similar Photos", "Find Similar Photos", "Looking through your photos…", "3,000 of 8,000 photos checked", "12 photos could not be checked". The word Cluster, and the words Distance, score, confidence, threshold and analysis, appear on no screen.

### Renaming

Cluster becomes Photo Group in the code, the tests, the screens' identifiers, the docs and the scripts that name it, with the glossary. It is one wide mechanical change and lands on its own, with nothing else in it, so that the other tickets build on it. The past of the app, such as spec 0001 and its log, stays as written. `CLAUDE.md` and `docs/setup.md` follow the code.

### The name and the icon

- The display name is "Photo Cleaner". The request for Access reads: "Photo Cleaner looks through the photos on this iPhone to find similar ones. They never leave your device." The target, the module, the repo and the bundle ID stay.
- The icon is the Icon Composer document in `docs/specs/0002-app-icon/`, generated by code from shapes. The ticket moves it into the app target, and the build shows no warning for it.

## Testing Decisions

A good test drives a seam from outside and asserts what the User or a caller would see, as in spec 0001. Every number of this spec that marks an edge has a test on each side of it.

1. **The Library Model**, in the package, with the in-memory library, the stand-in analyzer, an in-memory store and a stand-in for iOS's background task:
   - launch with stored groups, without any, and with Photos gone meanwhile;
   - the check: states, new and edited Photos, after a complete, a cancelled and an unfinished Scan;
   - the background: a tapped Scan that goes on, one whose task iOS refuses, one whose task iOS ends, one cancelled in the app, and a Check that pauses;
   - review: Done, Keep All, reopening, the next group, persistence, and a group whose Photos change;
   - deletion: reviewed groups only, the favorites and last-Keeper rules, the Photos that changed right before it, declined, failed, and the effect on groups, Analyses and Decisions;
   - the sizes: known, partly unknown, and none;
   - the settings' update from spec 0001 and the reset.
2. **Grouping and ranking**, on made-up Distances: the threshold's edges, 120 and 121 seconds, the copy's edge at 0.10, a chain that splits, two possible groupings where the closest wins, the same result in any input order, the order by newest Photo, screenshots, and the speed limits.
3. **Vision on the Mac**: what spec 0001 tests stays. The copies and different images of its tests are held against the new default of 0.18.
4. **The screens**, with XCUITest on the Stand-ins, with a screenshot per story that has a surface:
   - the Stand-ins get their own question by iOS for a deletion, with Delete and Don't Allow, and Fixtures for a series with a chain, reviewed groups and a library that changes while the app is away;
   - **one test deletes for real**, in the simulator's own library, only Photos of the Seed: it answers iOS's alert through Springboard, and checks through the Readout that the chosen ones are gone and everything else is as it was. A second one answers Don't Allow and checks that nothing changed. The stock photos are never among the Photos chosen. The test that the app changes nothing stays for everything but the deletion.

**Not testable by agents**: the Scan in the background on a device, and real Photos. They are the User's checklist.

### What the User checks on the iPhone

`docs/setup.md` gets these items, and the findings go to `docs/research/calibration.md`:

- a Scan that goes on in the background, with another app in front and with the iPhone locked, how long it takes against one in the foreground, and what the Live Activity shows;
- whether a build with a Personal Team runs it;
- whether 0.18 fits under the new rule, with how many groups the app finds;
- whether the Suggestion's photo is the one the User would keep;
- a first deletion of one group, then of several, and where the photos are afterwards;
- how long the launch takes until the groups show and until the check is done.

## Out of Scope

- A Scan overnight, or any Scan the app starts in the background.
- Deleting from groups that were not reviewed, and accepting all Suggestions at once.
- The Dry Run.
- Bursts beyond their key photo, and videos.
- Undoing a deletion in the app: the Photos app's Recently Deleted does that.
- The App Store, signing for a release, and languages other than English.
- The LLM tiebreaker.

## Further Notes

- **The thresholds are tuned on one library, under the old rule.** The new rule, where every Photo must be close to every other, splits groups that were chained before, so the User's 0.18 may prove strict. The slider and the checklist are there for that.
- **iOS may end a Scan in the background** at any time. Developers report a slowdown of 4 to 5 times there, and ends after 30 to 60 minutes. Apple confirms neither. Nothing is lost when it happens.
- **Known faults of iOS**: for some 48 MP ProRAW Photos, iOS never asks about a deletion, and later requests wait until the app is launched again.
- **Deleting changes the rule of spec 0001** that trying the app is safe. Everything that deletes goes through one function, behind the review, the summary and iOS's own question.
