# Grilling session: scanning the library and clustering (2026-11-28)

## Starting brief

The User's draft of the whole app, in German, under the title "DupeCleaner": scan the photo library on the device, group duplicates and similar series into clusters, suggest the best photo of each, and delete the rest in batches after confirmation. It names the frameworks (PhotoKit, Vision, SwiftData), a scan pipeline with a cache, clustering by feature-print distance within a time window, a quality score, an optional LLM tiebreaker, the review screens, deletion in batches with a dry run, and six milestones, M1 to M6.

## Facts gathered

- **The repo's decisions so far**: the logic in the package `Core/`, tested by `swift test` on the Mac (ADR 0002); iOS 26.0 as the minimum; no development team in the project; agents never run the app on a device; English until a spec decides otherwise.
- **Vision, PhotoKit and SwiftData under test**: `docs/research/vision-photokit-swiftdata-in-tests.md`. In short: the three Vision requests the draft names work on the Mac and return nothing usable in the simulator; the simulator's photo library can be seeded, read and deleted from by a UI test that taps the system's alerts; SwiftData runs under `swift test`.

## Round 1

| #   | Question                         | Recommendation                                                                                                                                                         | Answer                                              |
| --- | -------------------------------- | ---------------------------------------------------------------------------------------------------------------------------------------------------------------------- | --------------------------------------------------- |
| Q1  | How much goes into spec 0001     | M1 and M2 only: scan, cache, clustering and the debug view. M3 to M5 become spec 0002, after the User has calibrated the thresholds on the phone. M6 is its own spec.  | as recommended                                      |
| Q2  | The LLM tiebreaker               | Its own later spec. Until then the app makes no network request.                                                                                                       | as recommended                                      |
| Q3  | The minimum iOS version          | Keep iOS 26.0, if the User's phone runs it. The draft's iOS 18 was only the floor of the aesthetics request.                                                           | the phone runs the latest iOS: 26.0 stays           |
| Q4  | Running on the User's phone      | The team ID in a git-ignored `App/Local.xcconfig`; the User builds from Xcode. A build on the device is a step of the User's, not a ticket's criterion.                | as recommended                                      |
| Q5  | Where the code lives             | Keep ADR 0002: clustering, scoring and the scan's orchestration in `Core/`; the photo library, Vision and persistence behind protocols.                                | as recommended                                      |
| Q6  | The app's name                   | Keep the target and bundle ID; change the display name to "DupeCleaner".                                                                                               | **keep PhotoDupCleaner**, and "Photo Dup Cleaner"   |
| Q7  | The app's language               | German only, in a String Catalog.                                                                                                                                      | **English only**; no German for now                 |
| Q8  | The domain's words               | Photo, Scan, Analysis, Cluster, Duplicate, Similar, Keeper, Suggestion, Reclaimable Space, Dry Run (`GLOSSARY.md`). "Asset" stays a word of the PhotoKit adapter.      | as recommended                                      |
| Q9  | What a tier belongs to           | A Cluster is a Duplicate only if every edge in it is under the duplicate threshold; otherwise it is Similar.                                                           | as recommended                                      |
| Q10 | Chains through transitive merges | Accept them in spec 0001, show each Cluster's largest distance in the debug view, and decide the rule in spec 0002 with the calibration's data.                        | as recommended                                      |
| Q11 | `NOTES.md`                       | None. The calibration's findings go to `docs/research/calibration.md`.                                                                                                 | as recommended                                      |

## Round 2

Every recommendation was accepted.

| #   | Question                              | Recommendation, accepted                                                                                                                                                                                                                  |
| --- | ------------------------------------- | ----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| Q12 | Which Vision API                      | The Swift API of iOS 18 and later, whose results are `Sendable` and `Codable`. Distances are then squared Euclidean, and every threshold is on that scale.                                                                               |
| Q13 | Where each adapter lives              | The Vision analyzer and the SwiftData store in `Core/`, tested on generated images and an in-memory store. The PhotoKit adapter in the app target, behind a protocol `Core/` defines.                                                     |
| Q14 | What UI tests scan                    | An in-memory library of generated images and a stand-in analyzer that derives a fingerprint from the pixels, both in debug builds only and chosen by a launch argument. One smoke test reads the simulator's real library.               |
| Q15 | What counts as verified               | Agents prove the analyzer on generated images, resume and the cache in unit tests, and the clustering's speed on 8,000 synthetic Analyses. The criteria on real photos are a checklist of the User's on the phone, in `docs/setup.md`.   |
| Q16 | What an Analysis holds                | The feature print and metadata. Analyses carry a version, and spec 0002 analyzes again once for the scores.                                                                                                                               |
| Q17 | Are Clusters stored?                  | No: they are computed from the Analyses, so that a moved threshold groups anew without a Scan.                                                                                                                                            |
| Q18 | The results screen                    | One screen, Calibration: sliders for both thresholds and the time window; the Clusters with tier, size and largest distance; each Cluster's pairs with distance and time gap; the Near Misses. No settings screen yet.                    |
| Q19 | Duplicates far apart in time          | Every Photo is compared with every other for the Duplicate tier, in place of the draft's buckets by second and size. Similar stays within the time window. If that proves too slow, the buckets are the fallback.                         |
| Q20 | Starting thresholds                   | Duplicate under 0.10, Similar under 0.50, a time window of 120 seconds, at most 20 neighbours. Guesses, to be moved on the Calibration screen.                                                                                            |
| Q21 | Which Photos a Scan leaves out        | Screenshots, with a switch. Hidden photos always, without one. Of a burst only its key photo, a known gap.                                                                                                                                |
| Q22 | The library changing between Scans    | No change observer yet. Each Scan reads the library and reconciles: new and edited Photos are analyzed, and the Analyses of Photos that are gone are removed.                                                                             |
| Q23 | A Scan and the background             | The screen stays awake during a Scan. The background pauses it and the foreground resumes it. No background processing.                                                                                                                   |
| Q24 | iCloud downloads and "no network"     | The retry with network access stays. The rule reads: the app itself opens no network connection; iOS may fetch a thumbnail from iCloud Photos. The Calibration screen counts those Photos.                                                |

## Round 3

Every recommendation was accepted. While answering, the User added a requirement, which Q30 placed.

| #   | Question                                   | Recommendation, accepted                                                                                                                                                                                  |
| --- | ------------------------------------------ | --------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| Q25 | Photo access                               | Limited access scans the selected Photos and says so, with a button to change the selection. Denied or restricted access shows why and opens the app's page in Settings. The prompt comes with the first Scan. |
| Q26 | After a cancelled Scan                     | The Clusters of the Analyses that exist, marked as partial ("3,000 of 8,000 Photos analyzed"). The next Scan continues.                                                                                  |
| Q27 | A Photo that cannot be analyzed            | The Scan goes on, counts it as not analyzed, and the next Scan tries it again.                                                                                                                            |
| Q28 | Holding the comparison of all pairs to a limit | A test: 8,000 synthetic Analyses cluster in under 10 seconds, and the measured time is written down. Above about 3 seconds, the ticket comes back to the User with the buckets as the fallback.        |
| Q29 | An ADR for the stand-ins                   | ADR 0003: UI tests run on stand-ins for Vision and the photo library, and the thresholds are on the scale of Vision's newer API.                                                                         |

**The User's requirement**: "The app should decide and mark the best photo, that should be shown and selected by the user; by default the computed best photo is selected to be kept." In the glossary's words: each Cluster has a Suggestion whose Keeper the app computes and marks, and the User may choose another.

| #   | Question                         | Recommendation, accepted                                                                                                                                                                                          |
| --- | -------------------------------- | ----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| Q30 | Where the Keeper's Suggestion goes | Into spec 0001: the Scan scores each Photo, each Cluster shows its Keeper, and the User may choose another, which is saved. Deletion, its summary, Reclaimable Space and the Dry Run stay in spec 0002.         |

Q30 changes two earlier answers:

- **Q16**: an Analysis holds the scores too (aesthetics, face capture quality, sharpness) from the first Scan on. No second analysis is planned.
- **Q18**: the screens show each Cluster's Keeper and let the User choose another; they are no longer for Calibration alone.

## Round 4

Every recommendation was accepted.

| #   | Question                          | Recommendation, accepted                                                                                                                                                                                                                                       |
| --- | --------------------------------- | -------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| Q31 | Favorites                         | Never suggested for deletion: a Cluster's favorites are all its Keepers. Favorite and edited status are read from the library at every Scan, not from the stored Analysis. A favorite cannot be un-kept in the app; the User unfavorites it in Photos first. |
| Q32 | Edited Photos                     | A rule above the score: an edited Photo ranks ahead of every unedited one, and among edited ones the score decides. Favorites rank ahead of both. A switch turns the rule off.                                                                               |
| Q33 | Normalizing the score             | Each component keeps its own scale where it has one: aesthetics from -1..1 to 0..1, face capture quality as it is. Sharpness and pixel count are divided by the Cluster's highest value. A component on which all Photos are equal adds nothing.            |
| Q34 | Faces in only some Photos         | The face component counts only when every Photo of the Cluster has a face; otherwise its weight is spread over the others in proportion, for the whole Cluster.                                                                                              |
| Q35 | Several Keepers                   | Tapping a Photo toggles its Keeper mark. A Cluster keeps at least one Photo: its last Keeper cannot be un-marked.                                                                                                                                              |
| Q36 | What a Decision is attached to    | The exact set of Photos the User saw. It applies only while the Cluster holds exactly those; otherwise the Suggestion applies again, and the Cluster is marked as changed since the Decision. A Decision is kept, and returns when the Cluster does.          |
| Q37 | Ignoring a Cluster                | Spec 0002.                                                                                                                                                                                                                                                     |
| Q38 | The screens                       | Clusters: the list, with tier, size, largest distance, thumbnails with the Keeper first, a filter by tier, and the Scan's state at the top. Cluster: the grid with Keeper badges, scores and their components, the confidence, and each pair's distance and time gap; tap toggles a Keeper, a long press shows the Photo full-screen, loading the original, from iCloud if need be. The Calibration panel, opened from Clusters: the thresholds, the time window, the weights, the edited and screenshot switches, and the Near Misses. Every change groups and ranks again at once. |

## Round 5

Every recommendation was accepted.

| #   | Question                                   | Recommendation, accepted                                                                                                                                                                                                       |
| --- | ------------------------------------------ | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------ |
| Q39 | Screenshots, and changes acting at once    | Screenshots are analyzed like every Photo; the switch leaves them out of grouping only, so it acts at once. Hidden Photos are never read.                                                                                      |
| Q40 | Slider ranges, Near Misses and speed       | Duplicate 0 to 0.5, Similar 0 to 1.0, time window 10 seconds to 10 minutes. The distances the widest settings need are computed once after a Scan; a moved slider only filters, and grouping again takes well under a second, which a test holds. A Near Miss is a pair at most 0.2 above the Similar threshold; the panel lists the 200 closest. |
| Q41 | The order of the Clusters list             | Newest first, by the date of each Cluster's earliest Photo.                                                                                                                                                                    |
| Q42 | Enforcing "no network"                     | A check in `make check` fails when `App/` or `Core/` uses `URLSession`, the `Network` framework or another way to open a connection.                                                                                           |
| Q43 | The permission text                        | "Photo Dup Cleaner looks through the photos on this iPhone to find duplicates. They never leave your device." No privacy manifest until the App Store.                                                                        |

## Shared understanding

### Scope

- Spec 0001, "Scan and Clusters", covers the draft's M1 to M3 and the choice of Keepers from M4: the app scans the library, groups the Photos into Clusters, suggests each Cluster's Keepers, and lets the User choose others.
- Spec 0002 brings deletion, its summary, Reclaimable Space, the Dry Run, ignoring a Cluster and the observer of library changes. The LLM tiebreaker gets a spec of its own. Videos and bursts wait for v2.
- English only. Display name "Photo Dup Cleaner". iOS 26.0 and later, iPhone only.

### Access

- The prompt for full access comes with the first Scan, with the purpose string of Q43.
- Limited access scans the selected Photos, says so, and offers to change the selection.
- Denied or restricted access explains why nothing can be scanned and opens the app's page in Settings.

### The Scan

- **What it reads**: every image of the library but hidden ones, sorted by creation date. Screenshots are analyzed and left out of grouping while their switch is off, which it is by default. Of a burst, only its key photo.
- **Reconciling**: it first reconciles with the library. Photos that are new, or edited since their Analysis, are analyzed; the Analyses of Photos that are gone are removed.
- **Thumbnails**: each Photo is analyzed on a thumbnail of 512 × 512, aspect fit. It is loaded from the device first, and from iCloud only where there is none; the Scan counts those Photos. Originals are never loaded by a Scan.
- **An Analysis** holds:
  - the feature print, from Vision's newer API;
  - aesthetics (overall score, utility);
  - the lowest face capture quality of the Photo's faces, or none;
  - sharpness, as the variance of the Laplacian on the grayscale thumbnail;
  - pixel size and creation date.

  It carries a version, and is keyed by the Photo and its modification date. Favorite and edited status are read from the library at every Scan instead.
- **Running**: up to 4 Photos are analyzed at once, and Analyses are saved in batches of 100. Progress shows while a Scan runs, and the screen stays awake.
- **Interruptions**: the User may cancel at any time. The background pauses a Scan, and the foreground resumes it. Nothing analyzed is lost; the next Scan continues.
- **Failures**: a Photo that cannot be analyzed is counted, skipped, and tried again by the next Scan.

### Grouping

- **Candidate pairs**:
  - for Similar: pairs within the time window (default 120 s), at most 20 neighbours per Photo;
  - for Duplicate: every pair of the library.
- **Edges and Clusters**: an edge joins two Photos closer than the Similar threshold, and connected Photos form a Cluster. A Cluster is a Duplicate when every edge in it is under the Duplicate threshold, and Similar otherwise.
- **Defaults** are guesses for Calibration: Duplicate 0.10, Similar 0.50, on the squared scale of ADR 0003.
- **Clusters are never stored.** The distances are computed once after a Scan, and a changed threshold, window or switch groups again at once.
- **Speed**: 8,000 synthetic Analyses group in under 10 seconds, and grouping again after a change takes well under a second. If the first measurement exceeds about 3 seconds, the ticket comes back to the User.
- **Chains** through transitive edges are accepted for now. Each Cluster shows its largest distance, and spec 0002 decides the rule.

### The Suggestion

- **Rules, ahead of the score**:
  - favorites are always Keepers, and none can be un-kept in the app;
  - edited Photos rank ahead of unedited ones, unless the switch is off.
- **The score** is a weighted sum:

  | Component            | Weight | Scale                       |
  | -------------------- | ------ | --------------------------- |
  | Face capture quality | 0.35   | as it is                    |
  | Sharpness            | 0.25   | divided by the Cluster's highest |
  | Aesthetics           | 0.25   | -1..1 mapped to 0..1        |
  | Pixel count          | 0.15   | divided by the Cluster's highest |

  - The face component counts only when every Photo of the Cluster has a face; otherwise its weight is spread over the others in proportion.
  - A component on which all Photos are equal adds nothing.
- **The result**: a ranking, a Keeper, and a confidence, the gap between the first and second place.

### Decisions

- Tapping a Photo toggles its Keeper mark, and a Cluster keeps at least one Keeper.
- A Decision is saved with the exact set of Photos of its Cluster. It applies while the Cluster holds exactly those; otherwise the Suggestion applies, and the Cluster is marked as changed since the Decision.

### Screens

- **Clusters**:
  - the Scan's state at the top: running, partial ("3,000 of 8,000 Photos analyzed"), Photos not analyzed, Photos loaded from iCloud;
  - the Clusters, newest first, each with its tier, size, largest distance, and thumbnails with the Keeper first;
  - a filter by tier.
- **Cluster**:
  - the grid with the Keeper badges;
  - each Photo's score and its components, and the confidence;
  - each pair's distance and time gap;
  - tap toggles a Keeper; a long press shows the Photo full-screen, loading the original, from iCloud if need be.
- **The Calibration panel**: both thresholds, the time window, the weights, the edited and screenshot switches, and the 200 closest Near Misses (at most 0.2 above the Similar threshold). Its settings persist across launches.

### Rules

- The app opens no network connection itself. iOS may fetch a thumbnail or an original from iCloud Photos. A check in `make check` enforces this.
- No photo from anyone's library enters the repo; tests use generated images.

### Code and tests

- **`Core/`**: the Scan's orchestration, the grouping, the scoring, the Decisions, the Vision analyzer and the SwiftData store. The PhotoKit adapter sits in the app target, behind a protocol of `Core/`.
- **`swift test` on the Mac** proves:
  - the analyzer, on generated images;
  - resuming and reconciling;
  - the grouping, on synthetic distances;
  - the score's rules and edges;
  - the speed limits.
- **UI tests** run on the stand-ins of ADR 0003, chosen by a launch argument. One smoke test taps "Allow Full Access" and reads the simulator's own library through the real adapter.
- **The User's checklist** in `docs/setup.md` covers what needs real photos: a full Scan of the library, cancel and resume, a second Scan within seconds, known duplicates found, favorites kept. The findings go to `docs/research/calibration.md`.
- **On the phone**: the User's team ID goes in a git-ignored `App/Local.xcconfig`, which the project includes where it exists. The User builds to the phone from Xcode.

### Records

- `GLOSSARY.md`: Photo, Scan, Analysis, Cluster, Duplicate, Similar, Calibration, Near Miss, Keeper, Suggestion, Decision, Reclaimable Space, Dry Run.
- ADR 0003, and `docs/research/vision-photokit-swiftdata-in-tests.md`.
