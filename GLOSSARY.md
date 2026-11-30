# Photo Dup Cleaner

An iOS app that finds duplicate and similar photos in a person's photo library and helps clean them up. This is the language of its code, tests, issues and screens.

## Language

### Scanning

**Photo**:
One image in the photo library that the app considers. Videos are not Photos.
_Avoid_: Asset, image, picture

**Access**:
What the User lets the app read of the photo library: not yet asked, full, limited to the Photos the User selected in iOS's picker, denied, or restricted by something the User cannot change alone, such as Screen Time. A Scan reads the library only with full or limited Access.
_Avoid_: Authorization, permission

**Scan**:
One pass over the library that analyzes every Photo whose Analysis is missing or out of date, forgets the Analyses of Photos that are gone, and then groups the Photos into Clusters.
_Avoid_: Analysis run, sync

**Analysis**:
What the app keeps about one Photo as it was when analyzed, so that a later Scan need not look at it again while the Analysis is up to date. It is out of date once the Photo is edited, or once the app changes what an Analysis holds or how it computes one.
_Avoid_: Cache entry, fingerprint

**Original**:
A Photo at its full size, as the library holds it with its edits, which only the full-screen view loads, from iCloud Photos where the iPhone lacks it. A Scan analyzes a small thumbnail of each Photo instead. Every Photo has its Original, copies too: which of a Cluster's Photos stay is a matter of Keepers.
_Avoid_: Full-size image, master

### Grouping

**Distance**:
How far apart two Photos lie in what they show, as the app measures it from their Analyses: 0 for a Photo and its copy, and the more they differ, the more. The Duplicate and Similar thresholds are Distances.
_Avoid_: Difference, similarity, score

**Cluster**:
Two or more Photos that the app judges to show the same thing.
_Avoid_: Group, set

**Duplicate**:
The closer of the two tiers of a Cluster: every pair of its Photos that joins them is close enough to count as the same picture, whenever each was taken.
_Avoid_: Exact, identical

**Similar**:
The looser of the two tiers of a Cluster: at least one pair of its Photos that joins them is too far apart to count as the same picture, but close enough for two neighbours, as the shots of a series are.
_Avoid_: Near-duplicate, alike

**Series**:
Photos of one moment, its shots, taken one soon after the other, of which one would do. It is what the User took; the app groups the shots that lie close enough into a Similar Cluster.
_Avoid_: Burst, sequence

**Neighbour**:
Of a Photo, one of the next 20 Photos in creation order taken within the time window of it, counting every Photo, analyzed or not, but screenshots only while they are grouped. Only a neighbour can join a Photo as Similar.
_Avoid_: Candidate, nearby Photo

**Time window**:
How long after a Photo its neighbours can be taken: a setting.
_Avoid_: Interval, time span

**Time gap**:
How long apart two Photos were taken: the time from the earlier one's creation to the later one's. Beside their Distance, it tells how far apart a pair of Photos lies in time.
_Avoid_: Time difference, age, interval

**Calibration**:
Finding the Distances below which Photos count as Duplicate or Similar, by looking at the Clusters they produce on a real library.
_Avoid_: Tuning, debugging

**Calibration panel**:
The panel, opened from the Clusters screen, that holds every setting: the Duplicate and Similar thresholds, the time window, the weight of each component, and whether edited Photos are preferred and screenshots grouped. Every change groups and ranks the Photos again at once, without a Scan, and the settings are kept across launches. Below them it lists the Near Misses, so that the User sees what a looser Similar threshold would add before loosening it.
_Avoid_: Settings screen, debug view

**Near Miss**:
A pair of Photos that the app compared and found just too far apart to be Similar.
_Avoid_: Candidate, almost-match

### Cleaning up

**Keeper**:
A Photo of a Cluster that stays in the library.
_Avoid_: Best photo, winner, original

**Suggestion**:
The app's proposal for one Cluster: its Photos ranked, favorites first, then edited Photos unless the User turns that off, then by score; and which of them are its Keepers, and which are to be deleted.
_Avoid_: Recommendation, pick

**Score**:
How well a Photo does against the other Photos of its Cluster, from 0 to 1: its scores of the components that count in the Cluster, each weighted by a setting, summed and divided by the sum of their weights.
_Avoid_: Rating, grade

**Component**:
One of the four things a Photo's score is made of, of which it has a score of its own from 0 to 1: face quality, sharpness, aesthetics and pixel count. A component counts in a Cluster unless its Photos are all equal on it, and face quality only where every Photo has a face; the weight of one that does not count is spread over those that do, in proportion to theirs.
_Avoid_: Factor, criterion, metric

**Confidence**:
How close the choice of a Suggestion was: the score of its first-ranked Photo less that of the second, below 0 where a favorite or an edited Photo ranks ahead of one that scores higher.
_Avoid_: Certainty, margin

**Decision**:
The User's own choice of Keepers for one Cluster, made while seeing exactly its Photos, which takes precedence over its Suggestion while the Cluster holds exactly those Photos, and keeps every favorite besides. A Cluster that holds others since, such as a copy saved later, has changed since its Decision while no Decision holds exactly its Photos, and its Suggestion applies, until the User decides on its Photos as they are; the Decision is kept, and applies again once the Cluster holds its Photos again.
_Avoid_: Override, selection

**Reclaimable Space**:
The storage that deleting a Cluster's Photos other than its Keepers would free.
_Avoid_: Savings, freeable space

**Dry Run**:
A deletion that is only simulated and logged, and leaves the library as it is.
_Avoid_: Test mode, simulation

### Testing

**Stand-in**:
A replacement for the photo library, with the alert, the picker and the app's page in Settings in which the User answers about Access, or for Vision, so that tests and the simulator scan generated Photos instead of a real library. The one for Vision also analyzes the simulator's own library in the smoke test, since Vision gives no usable results in the simulator.
_Avoid_: Mock, fake, dummy

**Fixture**:
A named library of generated Photos for the Stand-ins, built for one scenario.
_Avoid_: Sample library, test data

**Seed**:
Photos generated in code, and a video, that the Readout adds to the simulator's own library through PhotoKit and removes once the UI test that asked for it is done, so that the PhotoKit adapter meets what the six stock photos lack: a favorite, an edited Photo, a screenshot, a burst, a hidden Photo, Photos on either side of a thumbnail's 512 pixels, which show one image and so form a Cluster, and a video.
_Avoid_: Test photos, seed data

**Readout**:
A screen of debug builds for the simulator that adds the Seed and lists what the PhotoKit adapter hands out of each Photo, of its thumbnail and of its Original, so that a UI test checks the adapter on the simulator's own library. It also lists all that the library holds, as PhotoKit reports it, videos and every frame of a burst too, and opens the Clusters screen on the library with the Seed, so that a UI test checks that what the User does there changes nothing in the library.
_Avoid_: Inspector, debug screen
