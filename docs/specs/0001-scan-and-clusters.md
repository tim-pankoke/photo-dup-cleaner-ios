# Spec 0001: Scan and Clusters

## Problem Statement

The User's photo library on the iPhone holds about 8,000 Photos, some 20 GB. Among them are duplicates, such as Photos imported twice or saved again from a messenger, and series of similar shots of one moment, of which one would do. Finding them by hand in the Photos app is impractical. It does not group a series of similar shots, nor say which shot of a series is the best.

Before anything can be deleted safely, two things are unknown:

- **Where the lines lie.** No one knows yet at which distance two Photos are Duplicates or Similar, since that depends on Vision's feature prints and on the library. The User has to see the Clusters that each threshold produces on the real library before trusting any of them.
- **Whether "best" can be computed.** It is open whether a score from sharpness, aesthetics, faces and resolution picks the Photo the User would pick.

## Solution

The app scans the library on the iPhone, groups its Photos into Clusters, and suggests each Cluster's Keeper. The User browses the Clusters, chooses other Keepers where the app chose wrong, and calibrates the thresholds and the score's weights with sliders that act at once. Nothing is deleted in this spec: deletion comes with spec 0002, on top of the Decisions made here.

- **The Scan** analyzes each Photo once, on a thumbnail, with Apple's Vision framework.
  - It keeps every Analysis on the iPhone, so a second Scan of an unchanged library takes seconds.
  - It can be cancelled at any time, pauses in the background, and continues where it stopped.
- **Grouping** compares Photos taken close together in time for the Similar tier, and every pair of the library for the Duplicate tier. Photos joined by a close enough pair form a Cluster.
- **The Suggestion** keeps favorites, prefers edited Photos, and ranks the rest by a weighted score. The User's own choice of Keepers, a Decision, takes precedence while the Cluster holds the Photos the User saw.
- **Privacy**: everything runs on the iPhone. The app opens no network connection of its own; only iOS may fetch a thumbnail or an original from iCloud Photos.

The decisions are in `docs/grilling/2026-11-28-scan-and-clusters.md`; what runs where under test is in `docs/research/vision-photokit-swiftdata-in-tests.md`; ADR 0003 records why the UI tests run on stand-ins.

## User Stories

### Access to the library

1. As the User, I want the app to ask for access to my photos only when I start my first Scan, so that I know why it asks.
2. As the User, I want the request to say that my photos never leave the iPhone, so that I can grant full access with confidence.
3. As the User who granted limited access, I want the app to say that it scans only the Photos I selected, so that I don't mistake a partial result for my whole library.
4. As the User who granted limited access, I want a button to change the selection, so that I can add Photos without going through Settings.
5. As the User who denied access, I want the app to explain that it cannot scan without it, and to open its page in Settings, so that I can change my mind in one tap.
6. As the User under restrictions such as Screen Time, I want the same explanation, so that I am not left with a dead screen.

### Scanning

7. As the User, I want to start a Scan with one tap, so that the app analyzes my library.
8. As the User, I want to see how many Photos have been analyzed out of how many, while a Scan runs, so that I know how long it will take.
9. As the User, I want the iPhone not to lock while a Scan runs, so that the Scan keeps going while I watch it.
10. As the User, I want to cancel a Scan at any time, so that I can use my phone for something else.
11. As the User, I want a cancelled Scan to lose nothing, so that the next Scan continues with the Photos it had not reached.
12. As the User, I want a Scan to pause when I leave the app and to resume by itself when I return, so that switching apps costs me nothing.
13. As the User, I want a second Scan of an unchanged library to finish in seconds, so that I can scan again whenever I like.
14. As the User, I want a Scan to analyze the Photos I added or edited since the last one, so that my results stay current.
15. As the User, I want a Scan to forget the Photos I deleted in the Photos app, so that no Cluster shows a Photo that is gone.
16. As the User, I want a Photo that cannot be analyzed to be counted and skipped, not to stop the Scan, so that one bad Photo does not cost me the rest.
17. As the User, I want such Photos tried again by the next Scan, so that a Photo that was unavailable offline is analyzed once it is available.
18. As the User, I want to see how many Photos could not be analyzed, so that I know the result is incomplete.
19. As the User with "Optimize iPhone Storage" on, I want a Scan to use the thumbnails on the iPhone and fetch from iCloud only where there is none, so that a Scan does not download my library.
20. As the User, I want to see how many Photos needed a fetch from iCloud, so that I know what a Scan cost in traffic.
21. As the User, I want my hidden Photos never to be read, so that what I hid stays hidden.
22. As the User, I want my videos left alone, since the app handles Photos only.

### Clusters

23. As the User, I want Photos that show the same picture grouped into one Cluster, so that I see each duplicate once, together with its copies.
24. As the User, I want a series of similar shots of one moment grouped into one Cluster, so that I can keep the best of them.
25. As the User, I want copies of one Photo found even when they were saved months apart, such as a Photo saved again from a messenger, so that duplicates do not hide behind their dates.
26. As the User, I want similar shots grouped only when they were taken close together in time, so that the same view photographed a year apart is not called a series.
27. As the User, I want each Cluster marked Duplicate or Similar, so that I know how alike its Photos are.
28. As the User, I want to filter the Clusters by tier, so that I can look at Duplicates alone.
29. As the User, I want the Clusters listed newest first, so that the list reads like the Photos app.
30. As the User, I want each Cluster in the list to show its tier, its number of Photos, its largest distance and its thumbnails with the Keeper first, so that I can judge it at a glance.
31. As the User, I want screenshots left out of the Clusters by default, with a switch to include them, so that screenshots do not crowd out my Photos.
32. As the User, I want the switch to act at once, without a new Scan, so that I can compare both views quickly.
33. As the User who cancelled a Scan, I want to see the Clusters of the Photos analyzed so far, marked as partial with how many of how many, so that I can start looking before the Scan is complete.
34. As the User before the first Scan, I want an empty list with a button to scan, so that I know what to do.

### Looking at a Cluster

35. As the User, I want to open a Cluster and see all its Photos in a grid, so that I can compare them.
36. As the User, I want each Photo's score and the components behind it, so that I can see why the app prefers one.
37. As the User, I want to see the Cluster's confidence, the gap between its first and second Photo, so that I know how close the choice was.
38. As the User, I want to see the distance and the time between each pair of Photos in the Cluster, so that I can tell how alike they are and how far apart they were taken.
39. As the User, I want to see each Photo full-screen with a long press, loaded at full quality and from iCloud if need be, so that I can judge details a thumbnail hides.

### Keepers and Decisions

40. As the User, I want the app to mark the Photo it computes as the best of each Cluster as its Keeper, so that I don't have to choose every time.
41. As the User, I want the Keeper selected to stay by default, so that accepting the app's Suggestion costs me nothing.
42. As the User, I want my favorites always kept, so that the app never proposes to delete a Photo I marked.
43. As the User, I want every favorite of a Cluster kept, when it has several, so that none of them is proposed for deletion.
44. As the User, I want the app not to let me un-keep a favorite, so that I unfavorite it in Photos first if I really want it gone.
45. As the User, I want a favorite I set after a Scan respected at the next Scan, so that the rule holds without a new analysis.
46. As the User, I want edited Photos preferred over unedited ones, so that the work I put into a Photo is kept.
47. As the User, I want to switch that preference off, so that the score alone decides when I prefer it.
48. As the User, I want to tap a Photo to make it a Keeper, or to stop keeping it, so that I can choose my own Keepers.
49. As the User, I want to keep several Photos of a Cluster, so that I can keep two different good shots of a series.
50. As the User, I want the app to keep at least one Photo of every Cluster, so that I cannot mark a whole Cluster for deletion by accident.
51. As the User, I want my choice saved, so that it is still there after the app restarts and after a new Scan.
52. As the User, I want my choice to apply only while the Cluster holds exactly the Photos I saw, so that a Photo that joins later is not decided without me.
53. As the User, I want a Cluster marked when it changed since my choice, so that I look at it again.
54. As the User, I want my choice back when the Cluster returns to the Photos I saw, such as after I move a slider back, so that experimenting with thresholds costs me no choices.

### Calibration

55. As the User, I want sliders for the Duplicate threshold, the Similar threshold and the time window, so that I can find the values that fit my library.
56. As the User, I want the Clusters to change at once when I move a slider, without a new Scan, so that I can see the effect of a value while I move it.
57. As the User, I want the Duplicate threshold never to exceed the Similar threshold, so that the two tiers stay in order.
58. As the User, I want sliders for the score's weights, so that I can tune which Photo the app suggests.
59. As the User, I want the Suggestions to change at once when I move a weight, so that I can see which weights pick the Photos I would pick.
60. As the User, I want to see the Near Misses, the pairs just too far apart to be Similar, closest first, so that I see what a looser threshold would add before I loosen it.
61. As the User, I want each Near Miss to show both thumbnails and their distance, so that I can judge whether they belong together.
62. As the User, I want my thresholds, weights and switches kept across launches, so that I calibrate once.
63. As the User, I want sensible starting values before I calibrate, so that the first Scan already shows useful Clusters.
64. As the User, I want each Cluster's largest distance between any two of its Photos, so that I notice a chain of shots whose first and last show different things.

### Privacy

65. As the User, I want the app never to open a network connection of its own, so that no Photo and nothing derived from one leaves my iPhone.
66. As the User, I want the app to read my photos only, and change nothing in my library in this version, so that trying it is safe.

### The User as developer

67. As the User, I want to build the app to my iPhone from Xcode with my own team ID, without that ID in the public repo, so that I can run it on my library.
68. As the User, I want a checklist of what to try on my iPhone after this spec is merged, so that I check what only real Photos can show.
69. As the User, I want a place to write down what calibration showed, so that the grilling of spec 0002 starts from real numbers.

## Implementation Decisions

### Where the code lives

- Everything but the PhotoKit adapter and the screens lives in the package `Core` (ADR 0002): the Library Model, the grouping, the ranking, the Decisions, the Vision analyzer, the store and the stand-ins. It builds for iOS and macOS, so `swift test` runs it on the Mac.
- The app target holds the PhotoKit adapter, which implements Core's photo library protocol, and the SwiftUI screens, which bind to the Library Model and decide nothing.

### The Library Model

One observable type, on the main actor, which the screens bind to. It is built from a photo library, an analyzer and a store, each behind a protocol of Core's, so that tests and the stand-ins replace them.

- **It exposes**:
  - the access state: not yet asked, full, limited, denied or restricted;
  - the Scan's state: idle, running, paused, cancelled, or complete;
  - the Scan's counts: Photos in the library, Photos analyzed, Photos not analyzed, Photos fetched from iCloud;
  - the Clusters, each with its tier, its Photos, its Suggestion, the Decision that applies to it if any, and whether it changed since a Decision;
  - the Near Misses;
  - the settings.
- **It accepts**: start a Scan, cancel it, pause and resume it (the app calls these on leaving and entering the foreground), toggle a Photo's Keeper mark in a Cluster, and change a setting.
- Analysis and grouping run off the main actor; the model publishes their results.

### The photo library protocol

- **What it offers**:
  - the access status, and a request for full access;
  - the Photos of the library as values: an identifier, the creation and modification dates, the pixel size, and whether the Photo is a favorite, edited (`hasAdjustments`) or a screenshot;
  - a thumbnail of a Photo as an image, from the device only or with network access allowed;
  - the original of a Photo, for the full-screen view.
- **The PhotoKit adapter**:
  - fetches images only, hidden ones excluded, and of a burst only its key photo, sorted by creation date;
  - asks for thumbnails of 512 × 512, aspect fit, high-quality delivery, with network access allowed exactly when the Scan allows it. It never asks again with network access on its own, since the Scan does (The Scan, iCloud): so iOS fetches from iCloud only what a Scan asked for, and the Scan knows which thumbnails came from there;
  - never loads an original during a Scan.
- The app sets `PHPhotoLibraryPreventAutomaticLimitedAccessAlert`, so that iOS does not ask about the selection on its own, and offers its own button that presents the limited-library picker.
- The purpose string reads: "Photo Dup Cleaner looks through the photos on this iPhone to find duplicates. They never leave your device."

### The Scan

- **Reconciling**: a Scan first reads the library's Photos and reconciles them with the stored Analyses.
  - A Photo without an Analysis, or whose modification date differs from its Analysis's, or whose Analysis has another version, is to be analyzed.
  - An Analysis whose Photo is gone is deleted.
- **Analyzing**: up to 4 Photos are analyzed at once, with a task group. Each new Analysis is saved in batches of 100, and the rest when the Scan stops for any reason. Progress is published as Photos complete.
- **Stopping**: cancelling stops the Scan after saving what is analyzed. Pausing does the same, and resuming starts a Scan that, by reconciling, continues where the last one stopped. There is no background processing.
- **iCloud**: a Scan asks the photo library for each thumbnail first without network access and, only where no image comes, again with it. A Photo whose thumbnail came only then is counted as fetched from iCloud.
- **Failures**: a Photo whose thumbnail does not come, even with network access, or that the analyzer cannot analyze, is counted as not analyzed and gets no Analysis; the next Scan tries it again.
- While a Scan runs, the app keeps the screen awake (`isIdleTimerDisabled`).
- Screenshots are analyzed like every Photo; whether they are grouped is a setting.
- Favorite, edited and screenshot status, and the pixel size, come from the library at every Scan and are never taken from a stored Analysis.

### The Analysis

- **What one Analysis holds**:
  - the Photo's identifier and its modification date at the time;
  - a version;
  - the feature print;
  - the aesthetics overall score, and whether Vision judged the Photo a utility image;
  - the lowest face capture quality of the Photo's faces, or none where Vision found no face;
  - the sharpness;
  - the date it was made.
- **The Vision analyzer** uses Vision's Swift API of iOS 18 and later (ADR 0003): `GenerateImageFeaturePrintRequest`, `CalculateImageAestheticsScoresRequest`, and `DetectFaceCaptureQualityRequest`.
- **Sharpness** is the variance of the Laplacian of the grayscale thumbnail, computed with Accelerate.
- **Storage**: Analyses are stored with SwiftData, keyed by the Photo's identifier. The feature print is stored as its 768 numbers.
- **The version** starts at 1. A change to what an Analysis holds or how a value is computed raises it, and each Photo is analyzed again by the next Scan.

### Distances

- **The scale**: the distance of two Photos is the squared Euclidean distance of their feature prints, the scale of `FeaturePrintObservation.distance(to:)` (ADR 0003).
- **Computing them**: the app computes distances itself from the stored numbers, with Accelerate: in blocks, as matrix products, from the squared norms and the dot products. It never calls Vision once per pair. A test holds the app's distance equal to Vision's own on generated images.
- **Once per Scan**: after a Scan, or at launch from the stored Analyses, the app computes the distances that the widest settings can need, and keeps them:
  - **all pairs** of the library at most 0.5 apart, the highest Duplicate threshold;
  - **time-window pairs**: each Photo with the next 20 Photos in creation order taken within 10 minutes of it, the widest time window, at most 1.2 apart (the highest Similar threshold plus the Near Miss band).

  A changed setting only filters these.

### Grouping

Plain functions in Core, from the kept distances, the Photos' dates and the settings, to Clusters and Near Misses. They do no I/O and take the distances as given, so that tests can give them any distances they need.

- **Candidate pairs for Similar**: each Photo with the next 20 Photos in creation order taken within the time window of it.
- **Edges**: an edge joins two Photos that are a candidate pair under the Similar threshold, or any pair under the Duplicate threshold.
- **Clusters**: the connected Photos, found by union-find; a lone Photo forms none. Screenshots take no part while their switch is off.
- **Tiers**: a Cluster is a Duplicate when every edge among its Photos is under the Duplicate threshold, and Similar otherwise.
- **The largest distance** of a Cluster is the largest distance between any two of its Photos, computed from their feature prints, so that a chain shows.
- **Near Misses**: candidate pairs for Similar whose distance is at least the Similar threshold and at most 0.2 above it, the 200 closest, closest first.
- **Order**: Clusters are ordered newest first, by the creation date of each Cluster's earliest Photo.

### Settings

| Setting               | Default   | Range                          |
| --------------------- | --------- | ------------------------------ |
| Duplicate threshold   | 0.10      | 0 to 0.5, and at most Similar  |
| Similar threshold     | 0.50      | 0 to 1.0, and at least Duplicate |
| Time window           | 120 s     | 10 s to 10 min                 |
| Weight: face quality  | 0.35      | 0 to 1                         |
| Weight: sharpness     | 0.25      | 0 to 1                         |
| Weight: aesthetics    | 0.25      | 0 to 1                         |
| Weight: pixel count   | 0.15      | 0 to 1                         |
| Prefer edited Photos  | on        |                                |
| Group screenshots     | off       |                                |

- The neighbour limit of 20 is a constant, not a setting.
- The weights need not sum to 1: the score divides by the sum of the weights in use.
- Settings persist across launches, in the same store as the Analyses.

### Ranking: the Suggestion

A plain function in Core, from a Cluster's Photos with their Analyses and library status, and the settings, to a Suggestion.

- **Order**:
  1. Favorites rank first.
  2. Then, while "prefer edited Photos" is on, edited Photos.
  3. Then all the rest.

  Within each group, the score decides.
- **The components**:
  - **Face quality**, as Vision gives it, 0 to 1. It counts only when every Photo of the Cluster has a face; otherwise its weight is spread over the other components in proportion to theirs, for the whole Cluster.
  - **Aesthetics**: the overall score, mapped from -1..1 to 0..1.
  - **Sharpness**: divided by the Cluster's highest.
  - **Pixel count**: divided by the Cluster's highest.

  A component on which every Photo of the Cluster is equal adds nothing, and its weight is spread like the face component's.
- **The score** is the weighted sum of the components in use, divided by the sum of their weights.
- **The Suggestion holds**:
  - every Photo's rank, score and components;
  - the Keepers: every favorite, or, where there is none, the first-ranked Photo;
  - the confidence: the score of the first-ranked Photo minus that of the second.

### Decisions

- **What a Decision holds**: the exact set of identifiers of the Cluster's Photos when the User made it, and the Keepers the User chose among them. It is stored with SwiftData and survives launches and Scans.
- **When it applies**: a Cluster whose set of Photos equals a stored Decision's takes that Decision's Keepers, and always its favorites besides. A Cluster for which some Decision holds a different set that shares Photos with it, while none holds its exact set, is marked as changed since the Decision, and its Suggestion applies.
- **Toggling a Keeper**:
  - The first toggle in a Cluster without a Decision creates one, starting from the Suggestion's Keepers.
  - A favorite cannot be un-marked, and neither can a Cluster's last Keeper.
- **Storage**: Decisions are never deleted by a moved slider; a Decision only waits until its Cluster returns.

### The screens

- **Access**: until access is granted, the start screen explains the Scan and has the Scan button; the first tap asks for access. Denied or restricted access shows why nothing can be scanned and a button that opens the app's page in Settings. Limited access shows a line above the Clusters that only the selected Photos are scanned, with the button to change the selection.
- **Clusters**:
  - The top shows the Scan's state: while it runs, its progress, how many Photos it could not analyze and fetched from iCloud so far, and a cancel button; afterwards how many Photos were analyzed out of how many, whether the result is partial, how many Photos could not be analyzed, and how many were fetched from iCloud; and the Scan button.
  - Below come the Clusters, newest first, each with its tier, its number of Photos, its largest distance, its thumbnails with the Keepers first, and a mark when it changed since its Decision.
  - A filter by tier: all, Duplicate, Similar.
  - Before the first Scan, an empty state with the Scan button.
- **Cluster**:
  - A grid of its Photos in rank order, each with its Keeper badge, its score and its components.
  - The Cluster's tier, confidence and largest distance.
  - The list of its pairs, with each pair's distance and time gap.
  - Tapping a Photo toggles its Keeper mark. A long press shows it full-screen, loading the original with network access allowed, with a progress indicator while it loads.
- **Calibration**: a panel opened from the Clusters screen.
  - The two thresholds and the time window, as sliders showing their values.
  - The four weights, as sliders.
  - The switches for edited Photos and screenshots.
  - The Near Misses, each with both thumbnails and its distance.
  - Every change groups and ranks again at once.
- The display name stays "Photo Dup Cleaner", and every text is English.

### The stand-ins

- **In Core, debug builds only**:
  - an in-memory photo library of generated images, with their dates and statuses;
  - an analyzer that derives the feature print from the pixels: a small grayscale version of the image, less its mean gray, as a unit vector, so that its distances are on the same squared scale as Vision's, from 0 to 4. Without the mean taken off, every number is positive and different images lie closer than 0.5. An image of a single gray level has no such vector and cannot be analyzed. It derives its scores from the pixels too.
- **Fixtures**: named sets of generated Photos, each built so that the default thresholds hold for it (copies closer than 0.10 under the stand-in, different images farther than 0.5). Each is a scenario:
  - copies far apart in time;
  - a series;
  - a chain;
  - favorites and edited Photos;
  - screenshots;
  - a library too large to scan quickly;
  - an empty library;
  - Photos that fail.

  The stand-in library also offers access states and pacing, so that a test can catch a Scan mid-way.
- **Launch arguments**: one chooses the stand-ins and a fixture, and one starts the app with an empty store. Release builds ignore both.
- Unit tests and UI tests use the same stand-ins and fixtures.

### No network

- A script, run by `make check` and tested like the others, fails when the Swift code in `App/` or `Core/` uses `URLSession`, `URLRequest`, the `Network` framework, `NWConnection`, `CFNetwork`, sockets or a web view.
- The PhotoKit adapter's network access for thumbnails and originals is iOS's, through PhotoKit, and allowed.

### Building to the iPhone

- The project includes an optional, git-ignored `App/Local.xcconfig`, in which the User sets the development team. Without it, the project builds for the simulator as before.
- `docs/setup.md` gets the steps and the User's checklist on the iPhone (see Further Notes).

### Glossary and ADRs

- The spec's words are the glossary's: Photo, Scan, Analysis, Cluster, Duplicate, Similar, Calibration, Near Miss, Keeper, Suggestion, Decision.
- ADR 0002 places the code; ADR 0003 the stand-ins and the scale of the thresholds.

## Testing Decisions

A good test drives a seam from outside, through its public interface, and asserts what the User or a caller would see: Clusters, Keepers, counts and states, never private state or the calls between parts. Every number of this spec that marks an edge has a test on each side of it, and every list a test with nothing in it.

### The seams

1. **The Library Model**, in Core, under `swift test`, with the in-memory library, the stand-in analyzer and an in-memory store.
   - **Access**: each access state; the request comes only with the first Scan.
   - **The Scan**:
     - the counts and states;
     - cancelling after some Photos, then a second Scan that analyzes only the rest;
     - pausing and resuming;
     - a second Scan of an unchanged library that analyzes nothing;
     - reconciling, with Photos added, edited and gone;
     - a Photo that fails, counted and tried again;
     - the count of Photos fetched from iCloud;
     - hidden Photos never read;
     - a raised version, which analyzes everything again;
     - the batches of 100, with a Scan stopped at 99, at 100 and at 101 Photos.
   - **Decisions**:
     - toggling, with the favorite and last-Keeper limits;
     - persistence across a new model on the same store;
     - a Decision that applies, is marked changed when a slider adds a Photo, and returns when it is moved back.
   - **Settings**: persistence; the Duplicate and Similar thresholds never crossing.
   - **Partial results**: Clusters after a cancelled Scan, marked as partial.
2. **Grouping and ranking**, in Core, under `swift test`, on synthetic distances and values.
   - **Grouping**:
     - the time window and the neighbour limit (the 20th neighbour paired, the 21st not; a gap at the window's edge);
     - Duplicates found across any time gap;
     - union-find on chains;
     - the tiers, with one edge above the Duplicate threshold;
     - the largest distance;
     - the screenshot switch;
     - Near Misses at the band's edges and the limit of 200;
     - the order newest first;
     - an empty library.
   - **Ranking**:
     - favorites, several favorites, edited Photos with the switch on and off;
     - each component's scale;
     - faces in every Photo and in only some;
     - equal components;
     - weights that do not sum to 1, and a weight of 0;
     - the confidence, and a Cluster of two.
   - **Speed**, on 8,000 synthetic Analyses with feature prints:
     - computing the distances and grouping takes under 10 seconds;
     - grouping again after a changed setting takes under 1 second.

     The implementer writes the measured times to `docs/research/grouping-speed.md`. If the first measurement of the first limit exceeds 3 seconds, the ticket stops and comes back to the User, with the draft's buckets by second and size as the fallback for Duplicates.
3. **The Vision analyzer**, in Core, under `swift test` on the Mac, with real Vision on images that the tests generate with Core Graphics.
   - an image and its copy at distance 0;
   - an image and its recompressed or resized copy closer than 0.10;
   - two different images farther than 0.5;
   - the app's own distance equal to Vision's `distance(to:)`;
   - an Analysis that survives the store;
   - aesthetics within -1 to 1;
   - no face on an image without one;
   - sharpness higher on a sharp image than on its blurred copy.

   In the simulator these requests return no usable results (ADR 0003), so they are never tested there.
4. **The screens**, with XCUITest in the simulator, on the stand-ins chosen by the launch arguments.
   - Each user story with a surface on the screen has a test that drives the app as the User would, asserts what the story says, and keeps a screenshot with `screenshot("<NN>-<slug>")`.
   - One smoke test runs the real PhotoKit adapter on the simulator's own library, which holds six stock photos. It taps "Allow Full Access" through the springboard, and asserts that a Scan counts the Photos and loads their thumbnails. It does not assert Clusters, since Vision gives no real results there.

### Prior art

- **Swift Testing in Core**: the test of `AppInfo`.
- **XCUITest and screenshots**: `HomeScreenTests` and `screenshot(_:)`.
- **Scripts and their tests**: `.github/scripts/*_test.sh` with `lib/testing.sh`, for the no-network check.
- **Facts on what runs where**: `docs/research/vision-photokit-swiftdata-in-tests.md`, including the main-actor trap of `performChanges` that spec 0002 will meet.

### What the User checks on the iPhone

Agents cannot run the app on a device, and nothing in the simulator analyzes real photos. After this spec is merged, the User builds to the iPhone and works through a checklist in `docs/setup.md`, writing findings to `docs/research/calibration.md`:

- a full Scan of the library, without a crash, with its duration;
- a cancel in the middle and a second Scan that continues;
- a second Scan of the unchanged library, and its duration;
- known duplicates found;
- favorites kept;
- the thresholds and weights that fit, with the Near Misses and largest distances that led there;
- chains found, and how often.

The spec check on `main` grades the user stories that need real Photos as not-applicable, naming this checklist.

## Out of Scope

- **For spec 0002**:
  - deleting Photos, in batches, through the system's confirmation;
  - the summary before deleting, and the hint at "Recently Deleted";
  - Reclaimable Space and file sizes;
  - the Dry Run;
  - ignoring a Cluster;
  - "apply all Suggestions";
  - sorting by Reclaimable Space;
  - the observer of library changes;
  - the rule for chains.
- **For a spec of its own**: the LLM tiebreaker, its API key, cost cap and notice.
- **For v2**: videos, and bursts beyond their key photo.
- **Never in v1**: the App Store, a privacy manifest, a Mac or iPad target, editing Photos, merging metadata, and languages other than English.
- **No settings screen**: the Calibration panel holds every setting.

## Further Notes

- **The defaults are guesses** on generated images: a recompressed copy measured about 0.01 and different images 1.25 or more. Real Photos will differ. The Calibration panel exists so that the User finds the real values, and spec 0002 starts from them.
- **Known gaps**:
  - Bursts count with their key photo only.
  - Chains merge transitively until spec 0002 decides a rule.
  - Face quality and aesthetics are untested on real Photos until the User's checklist.
- **The full-screen view** is the only place an original is loaded. It may fetch from iCloud, as the long press asks for it.
- **The app reads only.** Nothing in this spec writes to the photo library, so the User can try it on the real library safely.
