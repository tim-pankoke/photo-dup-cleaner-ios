# Photo Cleaner

An iOS app that finds very similar photos in a person's photo library and helps the User keep the best and delete the rest. This is the language of its code, tests, issues and screens.

## Language

### Scanning

**Photo**:
One image in the photo library that the app considers. Videos are not Photos.
_Avoid_: Asset, image, picture

**Access**:
What the User lets the app read of the photo library: not yet asked, full, limited to the Photos the User selected in iOS's picker, denied, or restricted by something the User cannot change alone, such as Screen Time. A Scan reads the library only with full or limited Access.
_Avoid_: Authorization, permission

**Scan**:
One pass over the library that analyzes every Photo whose Analysis is missing or out of date, forgets the Analyses of Photos that are gone, and then groups the Photos into Photo Groups. The User starts it with a tap, and it goes on when they leave the app while iOS runs its continued task.
_Avoid_: Analysis run, sync

**Continued task**:
iOS's task in which a Scan that the User started with a tap goes on once they leave the app, with its progress in a Live Activity, where they can cancel it. Where iOS refuses it as the Scan starts, the Scan pauses as the User leaves the app, as one without it does. iOS may also end it at any time: the Scan then pauses at once where the User is away, and otherwise as they leave the app. A resumed Scan and a Check have none.
_Avoid_: Background task, background job

**Check**:
What the app does by itself each time it opens, at launch and on each return to the foreground, once a Scan was complete, to find what changed in the library: it analyzes the Photos new to the library and those edited since their Analyses, as a Scan analyzes them, and groups the Photos again. A Check is no Scan: it changes neither the state of the Scan nor the Scan outcome, and it leaves to the next Scan the Photos that the last Scan, or a Check since, could not analyze, unless they were edited since, and those whose Analyses are out of date only because the app changed how it computes one. It runs only while the app is open: the screen says "Checking for changes…" and shows no progress, it keeps no screen awake, and it pauses as the User leaves the app, so that the next opening continues it.
_Avoid_: Auto scan, refresh, sync

**Scan outcome**:
How the last Scan ended, which the app keeps across launches: none yet, complete, cancelled by the User, or unfinished, where a pause ended it, as the User left the app or iOS ended its continued task while they were away, or the app ended while it ran. A running Scan counts as unfinished until it ends otherwise. When the app opens, an unfinished Scan resumes, a complete one is followed by a Check, and after one the User cancelled, or before the first, no Photo is analyzed until the User starts a Scan. "No similar photos found" shows only after a complete Scan.
_Avoid_: Outcome alone, result, end state

**Library check**:
What the app does each time it opens, at launch and on each return to the foreground: it reads the library and drops the Photos that are gone from the Photo Groups, so that a Photo Group left with one Photo is gone. Unlike a Check, it analyzes nothing: a Photo edited since its Analysis, or marked a favorite, stays, until a Scan analyzes it again. Where the last Scan was complete, a Check follows it, which does. On a return while a Scan goes on in its continued task, that Scan reads the library again in its place, and so drops the Photos that are gone, and goes on with the library as it is. At launch, the Photo Groups the store kept show before it, and so does how many each tab lists. It is checking until it is done, with its Check, and up to date after, as after a Scan that has read the library; as the User leaves the app, it stays checking until the app opens again. While it checks, the screen says "Checking for changes…", the lists scroll and the tabs switch, the Photo Groups can be opened and changed, and the User can start a Scan, which takes the Check's place.
_Avoid_: Refresh, sync, reload

**Analysis**:
What the app keeps about one Photo as it was when analyzed, so that a later Scan need not look at it again while the Analysis is up to date. It is out of date once the Photo is edited, or once the app changes what an Analysis holds or how it computes one. A Photo whose thumbnail does not come, even from iCloud Photos, or that the analyzer cannot analyze, gets none: it is not analyzed, and the screens count it as one that "could not be checked". The app keeps which Photos those are across launches, so that a Check leaves them to the next Scan.
_Avoid_: Cache entry, fingerprint

**Original**:
A Photo at its full size, as the library holds it with its edits, which only the full-screen view loads, from iCloud Photos where the iPhone lacks it. A Scan analyzes a small thumbnail of each Photo instead. Every Photo has its Original, copies too: which of a Photo Group's Photos stay is a matter of Keepers.
_Avoid_: Full-size image, master

### Grouping

**Distance**:
How far apart two Photos lie in what they show, as the app measures it from their Analyses: 0 for a Photo and its copy, and the more they differ, the more. The similarity threshold is a Distance.
_Avoid_: Difference, similarity, score

**Photo Group**:
Two or more Photos that the app judges to show the same thing: each is similar to every other, and each was taken within the time window of another of them or is a copy of one. On the screens, "Similar Photos", and "group" where they count them, as "12 groups to review". Its size is how many Photos it holds, not the storage they take, which is Reclaimable Space.
_Avoid_: Cluster, set, stack; Group alone in code, which is SwiftUI's

**Similar**:
Of two Photos: closer to each other than the similarity threshold, which the User moves with "How similar" in the Settings.
_Avoid_: Near-duplicate, alike

**Copy**:
Of a Photo: one so close to it that it counts as the same picture, whenever it was saved, such as a Photo saved again from a messenger: closer than the copy threshold of 0.10, which is fixed.
_Avoid_: Duplicate, exact, identical

**Series**:
Photos of one moment, its shots, taken one soon after the other, of which one would do. It is what the User took; the app finds the similar shots among them and forms a Photo Group.
_Avoid_: Burst, sequence

**Time window**:
How soon after a Photo another can be taken to join it in a Photo Group as a shot of the same moment: 2 minutes.
_Avoid_: Interval, time span

**Link**:
What joins two Photos in grouping: they are copies, or similar and taken within the time window of each other. Grouping goes through the links closest first, and each merges the Photo Groups of its two Photos where every Photo of one is similar to every Photo of the other. Photos linked one after the other form a chain, whose ends need not be similar: grouping splits it.
_Avoid_: Edge, connection

### Settings

**Settings**:
The screen that holds every setting: how similar Photos must be, and whether screenshots are included. Under Advanced, what finds the best Photo: the weight of each component, and whether edited Photos are preferred. One button resets them all to their defaults.
_Avoid_: Calibration, preferences

### Cleaning up

**Keeper**:
A Photo of a Photo Group that stays in the library. On the screens, it is marked "Keep", with a checkmark that the User toggles.
_Avoid_: Best photo, winner, original

**Keep mark**:
The checkmark in a filled green circle on a Photo that is a Keeper, and the empty circle on one that is not, which the User taps to toggle Keep. As a toggle changes it, it pops, with a selection haptic; one that stays, for a favorite or the last Keeper, does neither.
_Avoid_: Checkbox, badge, tick

**Suggestion**:
The app's proposal for one Photo Group: its Photos ranked, favorites first, then edited Photos unless the User turns that off, then by score; and which of them are its Keepers, and which are to be deleted.
_Avoid_: Recommendation, pick

**Score**:
How well a Photo does against the other Photos of its Photo Group, from 0 to 1: its scores of the components that count in the Photo Group, each weighted by a setting, summed and divided by the sum of their weights.
_Avoid_: Rating, grade

**Component**:
One of the four things a Photo's score is made of, of which it has a score of its own from 0 to 1: face quality, sharpness, aesthetics and pixel count. A component counts in a Photo Group unless its Photos are all equal on it, and face quality only where every Photo has a face; the weight of one that does not count is spread over those that do, in proportion to theirs.
_Avoid_: Factor, criterion, metric

**Decision**:
The User's own choice of Keepers for one Photo Group, made while seeing exactly its Photos, which takes precedence over its Suggestion while the group holds exactly those Photos, and keeps every favorite besides. Done and Keep All make one that is reviewed, which also holds when each of the group's Photos was last modified as the User reviewed it. One that toggling Keep makes is not, nor is one of spec 0001.
_Avoid_: Override, selection

**Reviewed**:
Of a Photo Group: the User confirmed its Keepers with Done, or kept all its Photos with Keep All, on its screen or by a swipe on its row of the Similar Photos tab, and has not toggled Keep in it since. The groups to review show on the Similar Photos tab, and the reviewed ones on the Reviewed tab, with the Delete button; each tab says under its title how many it lists, as "12 groups to review" and "3 groups", and nothing where it lists none. Only reviewed groups are deleted from. A group whose Photos change since is to be reviewed again, with the app's Suggestion.
_Avoid_: Approved, processed, resolved

**Order**:
How the Similar Photos tab lists the Photo Groups to review, which the User chooses in its menu "Sort By": Newest, newest first by their newest Photo, until the User chooses another; or Most Photos, the largest first, and of those as large, the newest first. Done and Keep All on a group's screen open the next group in it; the app keeps it across launches, apart from the Settings, whose reset leaves it, and the Reviewed tab stays newest first.
_Avoid_: Filter, which would hide groups; ranking, which a Suggestion gives a group's Photos

**Deletion**:
The one request to iOS to delete, of every reviewed Photo Group, the Photos that are not its Keepers, and never a favorite, once the User confirmed its summary of how many Photos go and how many stay. Right before it asks iOS, the app reads those Photos again, and leaves out each group of which one is gone, was modified since the User reviewed it, or became a favorite while it would be deleted: that group loses its Decision, and comes back for review, with the app's Suggestion. iOS asks the User once, and deletes the Photos to Recently Deleted. Its result is deleted, declined or failed, with the groups sent back for review; a deleted group is gone from the app, with its Decision and the Analyses of the deleted Photos, and its Keepers, where two or more stay and still form a Photo Group, form a new one, to review. It is the one change the app makes to the library.
_Avoid_: Purge, trashing, batch delete

**Reclaimable Space**:
The storage that deleting the Photos of the reviewed Photo Groups that are not their Keepers would free, once Recently Deleted is emptied: the sum of their sizes, each the sum of a Photo's resources, such as its edited version or the video of a Live Photo. The summary of a Deletion says "about" it, where the library knows every one of those sizes, "at least" the sum of those it knows, where it does not know some, and nothing where it knows none, as before iOS 27.
_Avoid_: Savings, freeable space

**Celebration**:
The yellow burst, with a count, with which the app marks the end of a chore: right after the last Photo Group to review is reviewed, and when a Deletion deleted Photos.
_Avoid_: Confetti, success screen, reward

### Testing

**Stand-in**:
A replacement for the photo library, with the alert, the picker and the app's page in Settings in which the User answers about Access, and iOS's question before a Deletion, for Vision, or for iOS's scheduler of continued tasks, so that tests and the simulator scan generated Photos instead of a real library, and a test chooses whether iOS runs the continued task of a Scan, which the simulator refuses. The one for Vision also analyzes the simulator's own library in the smoke test, since Vision gives no usable results in the simulator.
_Avoid_: Mock, fake, dummy

**Fixture**:
A named library of generated Photos for the Stand-ins, built for one scenario.
_Avoid_: Sample library, test data

**Seed**:
Photos generated in code, and a video, that the Readout adds to the simulator's own library through PhotoKit and removes once the UI test that asked for it is done, so that the PhotoKit adapter meets what the six stock photos lack: a favorite, an edited Photo, a screenshot, a burst, a hidden Photo, Photos on either side of a thumbnail's 512 pixels, which show one image and so form a Photo Group, and a video.
_Avoid_: Test photos, seed data

**Readout**:
A screen of debug builds for the simulator that adds the Seed and lists what the PhotoKit adapter hands out of each Photo, of its thumbnail and of its Original, so that a UI test checks the adapter on the simulator's own library. It also lists all that the library holds, as PhotoKit reports it, videos and every frame of a burst too, and opens the app's tabs, Similar Photos and Reviewed, on the library with the Seed, so that a UI test checks that what the User does there changes nothing in the library, and that a Deletion there deletes the Photos of the Seed chosen and nothing else.
_Avoid_: Inspector, debug screen
