# Grilling session: the number of Photo Groups, and the list while the app checks for changes (2026-12-06)

## Starting brief

The User's requirement after using the app that spec 0003 built: "while 'checking for changes' the list is not scrollable, there should be number indicating how many groups are found".

## Facts gathered

- **Spec 0003** is built: ticket #81 is merged as #82, and its tracking issue #79 is closed.
- **The Similar Photos tab** is one list in its navigation stack, titled "Similar Photos". From the top: the note on limited Access, the Scan's state with "Checking for changes…" and "Find Similar Photos", "No similar photos found" or "All groups reviewed", then the groups to review, under the partial mark where there is one (`App/PhotoDupCleaner/SimilarPhotosTab.swift`). No line says how many groups there are, and no tab carries a badge (spec 0003, Q7).
- **"Checking for changes…"** shows while the library check runs, at launch and on each return to the foreground, and during the Check that follows it after a complete Scan. The Check shows no progress (`GLOSSARY.md`, Check). While it checks, the Photo Groups can be opened and changed (`GLOSSARY.md`, Library check).
- **Why the list does not scroll while the app checks.** Nothing in the list stops it: it has no `.disabled` or `.id`, its rows keep their identity across updates, and the Photo Groups it lists change only a few times per opening. The main thread is busy instead. `LibraryModel` runs on the main actor, and it calls the SwiftData store (`SwiftDataStore`, a `ModelActor` with SwiftData's `DefaultSerialModelExecutor`). That executor runs each call on the thread that makes it. A probe on macOS 27.2 shows that a fetch called from the main actor runs on the main thread, and one called from a detached task does not, wherever the store was created. So the store's work blocks the screen:
  - The library check fetches every stored Analysis, 768 numbers each, and decodes them (`LibraryModel.swift`, the library check). The Check fetches them all again (`reconcile`).
  - Where a Photo is gone or edited, deleting its Analysis fetches them all a third time (`SwiftDataStore.deleteAnalyses`).
  - Each update of the Photo Groups saves them all (`SwiftDataStore`, the Photo Groups).
  - The Check, like a Scan, saves its new Analyses in batches of 100.
  On a library of thousands of Photos that takes seconds, and longer in the debug build that runs on the User's iPhone. Some smaller work of the model runs on the main thread too, such as matching the Analyses with the library: that makes the list stutter, but does not freeze it.
- **Reading the library, analyzing a Photo, grouping and the Suggestions run off the main thread already** (`PhotoKitLibrary.photos()`, `Grouping`, the analyzer).
- **What the tab lists while it checks.** At launch, the Photo Groups the store kept show at once. Once the library is read, they show again without the Photos that are gone, and once more at the end of the Check, with the new and edited Photos. During a Scan, they change once after it reads the library and once as it ends. So the number of groups listed is meaningful while "Checking for changes…" shows, and it changes in steps.
- **iOS 26 gives a navigation bar a subtitle** under its title (`navigationSubtitle`, available from iOS 26.0 in the SDK's SwiftUI interface), the app's minimum.

## Round 1

| #  | Question                           | Recommendation                                                                                                                                                                  | Answer         |
| -- | ---------------------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | -------------- |
| Q1 | Where the number of groups shows   | Under the tab's title, as the subtitle of the navigation bar: it stays in view as the list scrolls, takes no row, and shows during the check too.                                  | as recommended |
| Q2 | What it counts on Similar Photos   | The groups the tab lists, "12 groups to review": one fewer with each Done or Keep All.                                                                                          | as recommended |
| Q3 | The Reviewed tab                   | Its own count, in the same place, so that both tabs look alike.                                                                                                                | as recommended |
| Q4 | When it shows                      | Whenever the tab lists a group: at launch, during the check, during and after a Scan, changed as soon as the list changes. Without a group, none: the empty state, "All groups reviewed" or "No similar photos found" say so. | as recommended |

## Round 2

| #  | Question                                     | Recommendation                                                                                                                                                         | Answer         |
| -- | -------------------------------------------- | ---------------------------------------------------------------------------------------------------------------------------------------------------------------------- | -------------- |
| Q5 | Scope                                        | One small spec 0004 for both: the number of groups, and the list that scrolls while the app checks, so that the fix has its own acceptance criterion and test.          | as recommended |
| Q6 | When the list must scroll and open groups    | Whenever the app works through the library: the library check, the Check after it, and a Scan, which saves its Analyses the same way.                                  | as recommended |
| Q7 | The words of the two subtitles               | Similar Photos: "12 groups to review", "1 group to review". Reviewed: "3 groups", "1 group": the tab's title already says Reviewed.                                     | as recommended |

## Shared understanding

### Scope

- Spec 0004 does two things. Each tab says how many Photo Groups it lists. The list scrolls, and its groups open, while the app checks for changes and while it scans. Nothing else changes: what the app checks, scans, groups and deletes stays as specs 0001 to 0003 built it.

### The number of groups

- Each tab's navigation bar shows, under its title, how many Photo Groups the tab lists. Similar Photos: "12 groups to review", or "1 group to review". Reviewed: "3 groups", or "1 group".
- It counts exactly the rows the tab lists: Done or Keep All moves a group from one count to the other, and a toggle of Keep in a reviewed group moves it back.
- It shows whenever the tab lists at least one group: at launch, while "Checking for changes…" shows, during a Scan and after it. It changes as soon as the list does. While the app checks, it counts the groups as they show, which change in steps, not Photo by Photo.
- Where a tab lists no group, it shows none: the empty states, "All groups reviewed" and "No similar photos found" say so. Without Access, neither tab shows one.
- No tab carries a badge, as spec 0003 decided.

### The list while the app works

- During the library check, the Check that follows it, and a Scan, the list on either tab scrolls, and a tap opens a group, as at any other time, on a library of thousands of Photos.
- For that, the app does the work of its store, which reads and saves the Analyses, the Photo Groups and the rest, away from the main thread. Doing that work in a different way, such as fetching the Analyses once per opening, is not required.
- "Checking for changes…" stays as it is, with no progress, and so does the Scan's progress.

The User confirmed this shared understanding on 2026-12-06.
