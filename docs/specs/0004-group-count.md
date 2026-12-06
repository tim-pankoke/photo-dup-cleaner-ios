# Spec 0004: The Number of Groups, and a List That Scrolls While the App Works

## Problem Statement

Spec 0003 put the groups to review and the reviewed ones on two tabs. Using it on a library of thousands of photos shows two problems:

- **The list freezes while the app checks for changes.** At each opening, while "Checking for changes…" shows, the list of groups does not scroll, and a tap on a group does not open it, for seconds at a time. The same happens during a Scan. The User can only wait.
- **Nothing says how many groups there are.** To learn how much is left to review, or how many groups are ready to delete from, the User has to scroll through the whole list and count.

## Solution

- **Each tab says how many groups it lists**, under its title: "12 groups to review" on Similar Photos, "3 groups" on Reviewed. The number stays in view as the list scrolls, changes as soon as the list does, and shows only where the tab lists a group.
- **The list scrolls, and its groups open, while the app works**: during the check at each opening and during a Scan, as at any other time. The app reads and saves what it keeps about the library away from the screen's work.

What the app checks, scans, groups and deletes stays as specs 0001 to 0003 built it. The decisions are in `docs/grilling/2026-12-06-group-count.md`.

## User Stories

### The number of groups

1. As the User, I want the Similar Photos tab to say under its title how many groups are left to review, such as "12 groups to review", so that I know how much work is left without counting.
2. As the User, I want it to say "1 group to review" where one is left, so that the words read right.
3. As the User, I want the Reviewed tab to say under its title how many groups I reviewed, such as "3 groups", or "1 group", so that I know how many I am about to delete from.
4. As the User, I want the number to stay in view while I scroll the list, so that I see it wherever I am in the list.
5. As the User, I want the number to count exactly the groups the tab lists, so that it matches what I see.
6. As the User, I want Done and Keep All to take one from the Similar Photos number and add one to the Reviewed number at once, so that I see my progress as I review.
7. As the User, I want a reviewed group in which I toggle Keep to move back from the Reviewed number to the Similar Photos number, so that both numbers stay true.
8. As the User, I want the number of the groups the app kept to show at once at launch, before the check for changes ends, so that I see where I stand straight away.
9. As the User, I want the number to change as the check for changes drops or adds groups, so that it always counts the groups shown.
10. As the User, I want the number during a Scan and after it to count the groups the tab lists, so that it follows what the Scan found.
11. As the User, I want both numbers to follow a Deletion: the groups deleted from leave the Reviewed number, and those sent back for review join the Similar Photos number, so that I see what the Deletion did.
12. As the User, I want the partial groups of a Scan that stopped early to count like any other, so that the number matches the list under the partial mark.
13. As the User with limited Access, I want the numbers as with full Access, so that the tabs work the same.
14. As the User, I want no number on the Similar Photos tab where it lists no group, before the first Scan, with "No similar photos found" or with "All groups reviewed", so that the tab's own message says it.
15. As the User, I want no number on the Reviewed tab while no group is reviewed, so that "No Reviewed Groups" says it.
16. As the User without Access, I want no number on either tab, so that only the explanation that the app cannot find similar photos shows.
17. As the User, I want still no badges on the tabs, so that the app stays calm, as spec 0003 decided.

### The list while the app works

18. As the User, I want to scroll the Similar Photos list while "Checking for changes…" shows at launch, so that I can look through my groups while the app checks.
19. As the User, I want a tap on a group to open its screen while the app checks for changes, and to change the group there, so that I can review without waiting.
20. As the User, I want the same on each return to the app, while it checks again, so that coming back never freezes the list.
21. As the User, I want to scroll the list and open a group while a Scan runs, so that a long Scan does not lock me out of my groups.
22. As the User, I want the Reviewed list to scroll, and the tabs to switch, while the app checks or scans, so that the whole app stays usable.
23. As the User with a library of thousands of photos, I want all this as on a small library, so that the size of my library does not freeze the app.
24. As the User, I want "Checking for changes…", the Scan's progress, and the groups the check and the Scan end with to stay as they were, so that only the freezing goes.

## Implementation Decisions

### The number of groups

- **In the app target alone.** The Library Model already offers the groups to review and the reviewed ones; each number is the count of the groups its tab lists, read from the model as the list reads them, so that it changes as the list does.
- **A subtitle of the navigation bar**, which iOS 26 offers, under each tab's title: the tab's navigation stack shows the subtitle its tab gives, and none where it is not given.
- **The words**, inflected by count, as the app's other counts are: "1 group to review" and "12 groups to review" on Similar Photos, "1 group" and "3 groups" on Reviewed, the number in the system's format, as "1,234".
- **When it shows**: wherever the tab lists at least one group. None where it lists none, and none without Access, where the tab shows its explanation in place of its list.
- **The Photo Group screen** opened from a tab has its own title, as today, and no number.

### The store away from the main thread

- **The cause.** The Library Model runs on the main actor, and calls the SwiftData store. The store is a model actor with SwiftData's default model executor, which runs each call on the thread that makes it: called from the main actor, its fetches and saves run on the main thread. At each opening, the library check fetches and decodes every stored Analysis, and the Check fetches them again; deleting the Analyses of Photos gone or edited fetches them all; each change of the Photo Groups saves them all; a Check and a Scan save their new Analyses in batches. On thousands of Photos, that blocks the screen for seconds.
- **The decision.** Every call to the store, from the Library Model on the main actor, does its work off the main thread. The store keeps its interface: the Library Model, the Stand-ins and the tests call it as they do today.
- **What must hold.** The store's work stays serial: one call at a time, in the order the calls are made, so that a fetch after a save sees what was saved, and no two calls touch the store at once. The file of the store and what it holds do not change, so no migration is needed.
- **How**, such as an executor of the store's own or a context per call, is the implementer's choice, within these rules and SwiftData's.
- **Not required**: fetching the Analyses fewer times per opening, saving the Photo Groups only when they changed, or moving the Library Model's own matching of the library with the Analyses off the main actor. These make the app faster, but are not what freezes the list.
- **The Stand-ins use the same store**, so the UI tests run on the changed store too.

### What stays the same

- "Checking for changes…", which shows no progress, the Scan's progress and counts, the partial mark, the empty states, "All groups reviewed" and "No similar photos found", and every word that specs 0002 and 0003 decided.
- What the library check, the Check, a Scan and a Deletion do, and the groups they end with.

## Testing Decisions

A good test drives the app from outside and asserts what the User sees, as in specs 0001 to 0003. One test reaches inside: the store's unit test, since a small library never freezes the screen, so no UI test on the Stand-ins fails while the store works on the main thread.

1. **The screens, with XCUITest on the Stand-ins.** Each story with a surface on the screen has a UI test that keeps a screenshot. The tab queries learn to read a tab's subtitle. Prior art: `TabsTests`, `PhotoGroupsScreenTests`, `ReviewingTests`, `DeletingTests`, `OpeningTheAppTests` and `AccessScreenTests`, with their query files.
2. **New UI tests**:
   - the numbers after a Scan, in the singular and the plural, on both tabs;
   - Done, Keep All and a toggle of Keep moving a group from one number to the other;
   - the numbers at launch, while the check for changes is held with `--reading-pace`, and once it dropped a group whose Photo is gone;
   - the numbers after a Deletion;
   - no number before the first Scan, with "No similar photos found", with "All groups reviewed", on the empty Reviewed tab, and without Access;
   - the Similar Photos list scrolled, and a group opened, while "Checking for changes…" shows, and while a Scan runs, held with `--hold-after`; on a Fixture with more groups to review than the screen holds, which may be new;
   - the Reviewed list scrolled while the app checks for changes.
3. **One unit test of the store, with Swift Testing in `Core`.** Called from the main actor, each kind of the store's work runs off the main thread: fetching and saving Analyses, deleting them, and saving the Photo Groups and the Decisions. It fails today. Where it needs the store to tell where its work ran, that seam is in debug builds alone, as the Stand-ins are (ADR 0003), and the test inside `#if DEBUG`. Prior art: `SwiftDataStoreTests`.
4. **The store's and the Library Model's tests stay green**, and so do `RealLibraryTests`, which run the app on the store on disk.

## Out of Scope

- Showing the Check's progress, or how many groups a running Scan or Check has found so far.
- A badge on either tab.
- Counting Photos, or the space to free, next to the number of groups.
- Fetching the Analyses fewer times, saving less, or other work to make the check faster, beyond moving the store off the main thread.
- Moving the Library Model off the main actor.
- How the app is built for the User's iPhone, which is a debug build.

## Further Notes

- The User asked for this after using the build of spec 0003 on the iPhone, on a library of thousands of photos.
- A probe on macOS 27.2 showed SwiftData's default model executor running a fetch on the main thread when the main actor calls it, and off it when a detached task does, wherever the store was created. The same is expected on iOS, which ships the same SwiftData.
- The iPhone runs a debug build, without the compiler's optimizations, which makes the store's work slower still.
