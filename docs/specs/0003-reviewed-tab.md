# Spec 0003: The Reviewed Tab

## Problem Statement

Spec 0002 lets the User review each Photo Group with Done or Keep All, and then delete the Photos that are not Keepers from every reviewed group at once. All of it shares one list:

- **The reviewed groups sit at the end of the Similar Photos list**, in a section below every group still to review. To see what they decided, the User scrolls past all that is left to do.
- **The Delete button is at the very end**, below the reviewed groups. With many groups, it is far from where the User finished reviewing, and hard to find.
- **What is done and what is left look alike**: one list, told apart only by a section header.

## Solution

A tab bar at the bottom of the app, with two tabs:

- **Similar Photos**: the groups to review, with the Scan and everything else that the screen shows today above them.
- **Reviewed**: the reviewed groups, with the Delete button pinned at the bottom of the tab.

When no group is left to review, the Similar Photos tab says so, with a button that opens the Reviewed tab. A group opened from the Reviewed tab can be changed, and Done or Keep All there return to the Reviewed list. What Reviewed means, the Deletion, the Scan and the Settings stay as spec 0002 built them.

The decisions are in `docs/grilling/2026-12-05-reviewed-tab.md`.

## User Stories

### The tab bar

1. As the User, I want a tab bar with the tabs "Similar Photos" and "Reviewed", so that the groups I still have to review and those I finished are apart.
2. As the User, I want the tab bar shown at all times, before the first Scan and while no group is reviewed too, so that the app's layout does not change under me.
3. As the User, I want the app to open on the Similar Photos tab at each launch, so that I start where the work is.
4. As the User, I want the app never to switch tabs by itself, so that I stay where I am.
5. As the User, I want each tab to keep the group I opened in it while I look at the other tab, so that I don't lose my place.
6. As the User, I want no badges on the tabs, so that the app stays calm.
7. As the User, I want the Settings button in the navigation bar of both tabs, so that the Settings are one tap away wherever I am.

### Similar Photos

8. As the User, I want the Similar Photos tab to show the groups to review alone, newest first, so that it lists what is left to do.
9. As the User, I want the Scan's state, "Find Similar Photos", "Checking for changes…" and the note on limited Access at the top of the Similar Photos tab, as before, so that I find them where I am used to.
10. As the User, I want "No similar photos found", the partial mark and the start screen before the first Scan on the Similar Photos tab, as before, so that the tab still says what the app found.
11. As the User, I want "All groups reviewed" with a button that opens the Reviewed tab, once no group is left to review and at least one is reviewed, so that I find the Delete button.
12. As the User, I want Done and Keep All on a group opened from the Similar Photos tab to open the next group to review, or return to the list where none is left, as before, so that I get through many groups quickly.
13. As the User, I want a group I reviewed to leave the Similar Photos tab and show on the Reviewed tab, so that I see my progress.

### Reviewed

14. As the User, I want the Reviewed tab to show the reviewed groups, newest first by their newest photo, each as the list shows a group, so that I can check what I decided.
15. As the User, I want the Delete button pinned at the bottom of the Reviewed tab, above the tab bar, saying how many photos it deletes, so that I reach it without scrolling past every group.
16. As the User, I want the Delete button only where a reviewed group has a photo to delete, so that it never offers to delete nothing, as when I kept every group whole.
17. As the User, I want the Delete button to wait, with a line under it that says why, while a Scan runs or the app checks for changes, as before, so that I know when I can delete.
18. As the User, I want the Delete button to open the summary and the Deletion as before, so that deleting stays as safe as it was.
19. As the User, I want to open a reviewed group from the Reviewed tab and change it, so that I can correct myself before deleting.
20. As the User, I want Done and Keep All on a group opened from the Reviewed tab to return to the Reviewed list, so that correcting one group does not start a review of the others.
21. As the User, I want a reviewed group in which I toggle Keep to stay open, and to show on the Similar Photos tab once I go back, so that I see it needs my review again.
22. As the User, I want the groups deleted from to leave the Reviewed tab after a Deletion, and the groups sent back for review to show on the Similar Photos tab, so that I see what the Deletion did.
23. As the User, I want "No Reviewed Groups" and a line that the groups I finish with Done or Keep All show here, ready to delete, while none is reviewed, so that I know what the tab is for.
24. As the User without Access, I want the Reviewed tab to explain that the app cannot find similar photos, as the Similar Photos tab does, so that both tabs tell me the same.

## Implementation Decisions

### Where the change lives

- **In the app target alone.** The Library Model already offers what the tabs show: the groups to review, the reviewed ones, whether all are reviewed, the next group to review after a given one, the Photos a Deletion deletes, what it waits for and whether it can start. The package, the store, the Deletion and the Scan do not change.

### The tab bar

- **The root of the app becomes a tab view** with two tabs, each with its own navigation stack: "Similar Photos", with the icon of stacked squares that its start screen shows, and "Reviewed", with a checkmark in a circle. No tab carries a badge.
- **The selected tab** is state of the running app alone: each launch starts on Similar Photos, and nothing but the User's tap on a tab, or on the button of "All groups reviewed", changes it.
- **The Settings** open as a sheet from the gear in the navigation bar of either tab, as today.

### Similar Photos

- **Today's screen without the Reviewed section and the Delete button**: the note on limited Access, the Scan's state with "Find Similar Photos" and "Checking for changes…", "No similar photos found", the partial mark above the first group, and the groups to review. Its empty state before the first Scan and its explanation without Access stay as they are.
- **"All groups reviewed"** gains a button, "Go to Reviewed", that selects the Reviewed tab.
- **Done and Keep All** open the next group to review in place of the group's screen, or return to the list where none is left, as today.

### Reviewed

- **The list** holds the reviewed groups, in the model's order, newest first, with the same rows and links as the Similar Photos tab.
- **The Delete button** is pinned at the bottom of the tab, above the tab bar, outside the list: "Delete N Photos", destructive, shown where the reviewed groups have any Photo to delete. While the Deletion waits, the button cannot be tapped, and the line under it says what it waits for, in today's words. The line "Only the groups you reviewed." goes, since the tab says that. The button opens the Deletion's summary and the Deletion in a sheet, as today.
- **A group opened from this tab**: Done and Keep All review it, as today, and then return to the Reviewed list. The group's screen is told by the tab it was opened from what follows a review.
- **Toggling Keep** in a reviewed group makes it unreviewed, as today. Its screen follows the group and stays open; the group leaves the Reviewed list and shows on the Similar Photos tab.
- **Without a reviewed group**, before the first Scan too: "No Reviewed Groups", with the line "Groups you finish with Done or Keep All show here, ready to delete." **Without Access**: the same explanation as the Similar Photos tab.

### What stays the same

- The rows of the groups, the group's screen, the full-screen view, the summary and the Deletion, the Settings, and every word that spec 0002 decided.
- The Readout, in debug builds for the simulator, opens the tab view where it opened the Similar Photos screen, with its way back to the Readout.

### Glossary

- **Reviewed** now says that the groups to review show on the Similar Photos tab, and the reviewed ones on the Reviewed tab, with the Delete button.

## Testing Decisions

A good test drives the app from outside and asserts what the User sees, as in specs 0001 and 0002. Every story of this spec has a surface on the screen, so each has a UI test that keeps a screenshot.

1. **One seam: the screens, with XCUITest on the Stand-ins.** The UI tests' helpers that know the one list move to the tabs: the list of reviewing, which today asserts the groups to review above the header of the Reviewed section, asserts each tab's groups instead; the Delete button is found on the Reviewed tab, pinned, without scrolling. Prior art: `ReviewingTests`, `DeletingTests`, `PhotoGroupsScreenTests`, `AccessScreenTests` and their query files.
2. **New tests**:
   - the tab bar before the first Scan, without a reviewed group, and the app opening on Similar Photos;
   - each tab keeping the group opened in it;
   - the Settings opening from both tabs;
   - "All groups reviewed" and its button to the Reviewed tab;
   - Done and Keep All from the Reviewed tab returning to its list, and from the Similar Photos tab opening the next group;
   - toggling Keep in a reviewed group, which moves it to the Similar Photos tab;
   - the Delete button pinned while the reviewed groups are more than the screen holds, absent where only groups kept whole are reviewed, and waiting with its line during a Scan and a check;
   - a Deletion's effect on both tabs;
   - the empty Reviewed tab, and the Reviewed tab without Access.
3. **The Library Model gains no behavior**, so no unit test is added; its tests stay green.
4. **`RealLibraryTests`** reach the reviewed groups and the Delete button on the Reviewed tab: the test that deletes for real, the one that declines, and the one that the app changes nothing else.

## Out of Scope

- Changing what Reviewed means, what the Deletion deletes, the Scan or the Settings.
- Badges on the tabs.
- A Settings tab, a search tab, or more tabs.
- Remembering the selected tab across launches.
- Switching tabs by itself, such as after the last review.
- The open review findings of spec 0002's tickets.

## Further Notes

- The User asked for this after using the build of spec 0002 on the iPhone.
- iOS 26 draws the tab bar in Liquid Glass. Its options to shrink the tab bar while scrolling, and to add an accessory above it, are not used.
