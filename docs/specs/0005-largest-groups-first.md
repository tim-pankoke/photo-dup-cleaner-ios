# Spec 0005: The Largest Groups First, and a Swipe to Review

## Problem Statement

A Scan of a large library can find thousands of Photo Groups to review. Spec 0002 has the User confirm each one, and specs 0003 and 0004 made the tabs and the counts. Working through thousands of groups is still too slow:

- **The groups that matter most are scattered.** The Similar Photos tab lists them newest first. A group of 20 Photos, from which a Deletion would free 19, sits among hundreds of pairs, and nothing brings it forward.
- **Every review takes a detour.** To confirm a group, the User opens it, taps Done or Keep All, and the app opens the next one. Even where the row already shows the Keepers the User agrees with, there is no way to confirm it from the list.

## Solution

- **An order "Most Photos"** beside today's "Newest", chosen in a menu in the navigation bar of the Similar Photos tab. It lists the largest groups first, those of the same size newest first. The app remembers the order, and Done and Keep All on a group's screen open the next group in it.
- **A swipe on a row** of the Similar Photos tab reviews its group without opening it: to the left for Done, to the right for Keep All. A full swipe acts at once.

What a Photo Group, a Decision, Reviewed and a Deletion are stays as specs 0002 to 0004 built them: nothing is deleted before the Delete button, its summary and iOS's own question. The decisions are in `docs/grilling/2026-12-06-largest-groups-first.md`.

## User Stories

### The order

1. As the User, I want a button in the navigation bar of the Similar Photos tab, beside the gear, that opens a menu of orders, so that I can choose how the groups to review are listed.
2. As the User, I want the menu to offer "Newest" and "Most Photos", and to mark the order chosen, so that I see how the list is ordered.
3. As the User, I want "Newest" to list the groups newest first by their newest Photo, as today, and to be the order before I choose another, so that nothing changes until I ask for it.
4. As the User, I want "Most Photos" to list the groups with the most Photos first, so that I review and delete where it frees the most first.
5. As the User, I want groups with the same number of Photos listed newest first under "Most Photos", so that the order is predictable.
6. As the User, I want the size of a group to be how many Photos it holds, as its row says, so that the order matches what I read.
7. As the User, I want the app to remember the order I chose across launches, so that the largest groups stay first through the days it takes me to work through them.
8. As the User, I want Reset in the Settings to leave the order as it is, so that resetting how groups are found and ranked does not reorder my list.
9. As the User, I want Done and Keep All on a group's screen to open the next group to review in the order shown, the next largest under "Most Photos", so that I work down the list without returning to it.
10. As the User, I want the order to hold while the app checks for changes, during and after a Scan, and as groups come and go, so that the list does not jump back to another order.
11. As the User, I want the partial mark, the mark of a group changed since my Decision, and the number of groups under the title to stay as they are under either order, so that only the order changes.
12. As the User, I want the Reviewed tab to stay newest first, without the menu, so that the reviewed groups stay as I know them.
13. As the User with limited Access, I want the orders as with full Access, so that the tab works the same.
14. As the User, I want no menu where the tab lists no group, before the first Scan, without Access, with "No similar photos found" or with "All groups reviewed", so that the tab offers nothing that does nothing.

### The swipe

15. As the User, I want to swipe a row of the Similar Photos tab to the left to Done, which confirms the Keepers the row shows, as Done on the group's screen does, so that I confirm a group I agree with without opening it.
16. As the User, I want to swipe a row to the right to Keep All, which keeps all its Photos, as Keep All on its screen does, so that I skip a group that holds nothing to delete.
17. As the User, I want a full swipe to act at once, and a shorter one to show the button, which acts on a tap, so that I get through many groups quickly and can still stop halfway.
18. As the User, I want the group I swiped to leave the list for the Reviewed tab, and the numbers under the tabs' titles to change, as after Done or Keep All on its screen, so that I see my progress.
19. As the User, I want a swipe to delete nothing, so that the Delete button, its summary and iOS's question remain the only way to delete.
20. As the User, I want to open a group I swiped from the Reviewed tab and change it, as any reviewed group, so that a swipe I regret is easy to undo.
21. As the User, I want Done by a swipe on a group whose Keep I toggled before to confirm the Keepers I chose, as the row shows them, so that a swipe never puts back the app's Suggestion.
22. As the User, I want the swipes while the app checks for changes or scans, as Done and Keep All on a group's screen work then, so that I need not wait.
23. As the User, I want the rows of the Reviewed tab to have no swipe, so that I change a reviewed group only where I see it whole.
24. As a VoiceOver user, I want Done and Keep All offered as actions of the row, so that I can review from the list too.

## Implementation Decisions

### The order in the Library Model

- **The Library Model holds the order** of the groups to review: Newest or Most Photos, Newest by default. The groups to review it offers are in that order: under Newest, as today; under Most Photos, by how many Photos each holds, the most first, and among those of the same number, newest first by their newest Photo. The reviewed groups it offers stay newest first.
- **The next group to review** after Done or Keep All on a group's screen follows the same order: the first to review after the group reviewed, in the order of all the groups, or else, past the last, the first before it, as today's rule does in the order newest first.
- **The order is kept by the store**, beside the settings and not in them, so that Reset leaves it. SwiftData's lightweight migration adds it to a store that lacks it, which then gives Newest. Setting the order keeps it at once.
- **The order changes nothing else**: grouping, the Suggestions, the Decisions, what a Deletion deletes, and the Photo Groups the store keeps for the next launch stay as they are.

### The menu

- **A button in the navigation bar** of the Similar Photos tab, beside the gear, with the system's icon for sorting, which opens a menu titled "Sort By" with "Newest" and "Most Photos", the one chosen marked. It shows only where the tab lists at least one group.

### The swipe

- **The rows of the Similar Photos tab** gain swipe actions: on the trailing edge, a swipe to the left, "Done"; on the leading edge, a swipe to the right, "Keep All". A full swipe performs the action. They call the Library Model as Done and Keep All on the group's screen do, with the Keepers the group shows, its Suggestion's or the User's Decision.
- **No swipe on the Reviewed tab**: the tab's rows stay as they are. The row of a group is the same view on both tabs, so only the Similar Photos tab adds the swipes.
- **VoiceOver** offers the swipe actions as the row's actions, which SwiftUI does for swipe actions.

### Glossary

- **Photo Group** says that its size is how many Photos it holds, not the storage they take, which is Reclaimable Space.

## Testing Decisions

A good test drives the app from outside and asserts what the User sees, as in specs 0001 to 0004; the order also has tests of the Library Model, which holds it, as the Settings do.

1. **The screens, with XCUITest on the Stand-ins.** Each story with a surface on the screen has a UI test that keeps a screenshot:
   - the menu, its two orders and the one marked; the list under Most Photos, the largest first, ties newest first, on a Fixture whose groups differ in size in an order other than newest first, which may be new;
   - the order after a relaunch on the store kept, and after Reset in the Settings;
   - Done and Keep All on a group's screen opening the next largest under Most Photos;
   - the order while the app checks for changes, held with `--reading-pace`;
   - no menu before the first Scan, without Access, with "No similar photos found" and with "All groups reviewed"; the Reviewed tab without it;
   - a full swipe to the left and to the right, and a short swipe and a tap, each moving the group to the Reviewed tab and changing the numbers; Done by a swipe on a group with a Keep toggled, whose Keepers the Reviewed tab then shows; a swipe while the app checks for changes; no swipe on the Reviewed tab.
   Prior art: `ReviewingTests`, `TabsTests`, `NumberOfPhotoGroupsTests`, `SettingsTests`, `OpeningTheAppTests`, with their query files.
2. **The Library Model, with Swift Testing in `Core`.** The groups to review in either order, ties newest first; the reviewed groups newest first under either; the next group to review in either order, with the wrap past the last; the order kept by the store across a new model, untouched by Reset, and Newest from a store without it; groups that change while Most Photos holds. Prior art: `ReviewingTests` (the next group to review), `SettingsTests` and `SwiftDataStoreTests`.

## Out of Scope

- Filtering the groups by a minimum size, or hiding any.
- Ordering by the Photos a group would delete, or by the storage it would free.
- An order for the Reviewed tab.
- Done or Keep All for many groups at once.
- A swipe on the Reviewed tab, such as one that sends a group back for review.
- Changing what Done, Keep All, Reviewed or a Deletion mean.

## Further Notes

- The User asked for this after a Scan of a large library found thousands of groups to review.
- Faster review beyond the swipe, such as Done for many groups at once, would loosen spec 0002's rule that the User confirms each group, and needs a `/feature` of its own.
