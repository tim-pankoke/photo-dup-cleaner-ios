# Grilling session: the reviewed Photo Groups in a tab of their own (2026-12-05)

## Starting brief

The User's requirement after using the app that spec 0002 built: "the reviewed groups need to be in a separate tab".

## Facts gathered

- **Spec 0002** is built: its twelve tickets, #52 to #63, are merged.
- **The Similar Photos screen now** is one list in one navigation stack. From the top: the note on limited Access, the Scan's state with "Find Similar Photos" and "Checking for changes…", "No similar photos found" or "All groups reviewed", the groups to review, a section headed "Reviewed", and the Delete button with the footer "Only the groups you reviewed." The Settings open from a gear in the navigation bar (`App/PhotoDupCleaner/PhotoGroupsView.swift`).
- **Done and Keep All** open the next group to review in place of the group's screen, or return to the list where none is left (`LibraryModel.nextPhotoGroupToReview(after:)`). Toggling Keep in a reviewed group makes it unreviewed until the next Done.
- **The glossary** says of Reviewed: "The list shows the groups to review first, and the reviewed ones in a Reviewed section at its end." That sentence changes with this spec.
- **The app has no tab bar.** iOS 26 draws one in Liquid Glass, with a badge on a tab where the app sets one, and an optional accessory above it on every tab (`tabViewBottomAccessory`).

## Round 1

| #  | Question                     | Recommendation                                                                                     | Answer             |
| -- | ---------------------------- | -------------------------------------------------------------------------------------------------- | ------------------ |
| Q1 | What kind of tab             | iOS's tab bar at the bottom, with one tab for the groups to review and one for the reviewed ones.  | as recommended     |
| Q2 | Where the Delete button goes | On the reviewed groups' tab only, pinned at its bottom, so that it shows however long the list is. | as recommended     |
| Q3 | The names of the two tabs    | "To Review" and "Reviewed".                                                                        | **"Similar Photos" and "Reviewed"** |
| Q4 | Scope                        | Only the tab, as a small spec 0003; anything else gets its own `/feature`.                         | as recommended     |

## Round 2

| #   | Question                                        | Recommendation                                                                                                                                                                      | Answer         |
| --- | ----------------------------------------------- | ----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | -------------- |
| Q5  | Where the Scan's state and the library check go | On the Similar Photos tab only, with "Find Similar Photos" and the note on limited Access. Where Delete waits for a Scan or a check, the line under it says why.                   | as recommended |
| Q6  | Where the Settings open from                    | The gear in the navigation bar, on both tabs.                                                                                                                                       | as recommended |
| Q7  | Badges on the tabs                              | None: the Delete button says how many photos go.                                                                                                                                    | as recommended |
| Q8  | After the last group to review                  | The Similar Photos tab says "All groups reviewed", with a button that opens the Reviewed tab. The app never switches tabs by itself.                                               | as recommended |
| Q9  | Done or Keep All on a group opened from Reviewed | Back to the Reviewed list: the User came to correct one group. On the Similar Photos tab, both still open the next group to review.                                               | as recommended |
| Q10 | The Reviewed tab without a reviewed group       | "No Reviewed Groups", with one line: the groups finished with Done or Keep All show here, ready to delete. Without Access, the same explanation as the Similar Photos tab. The tab bar always shows both tabs. | as recommended |

## Shared understanding

### Scope

- Spec 0003 moves the reviewed Photo Groups from the end of the Similar Photos list to a tab of their own. Nothing else changes: what Reviewed means, the Deletion, the Scan and the Settings stay as spec 0002 built them.

### The tab bar

- iOS's tab bar, always shown, with two tabs: **Similar Photos**, the groups to review, and **Reviewed**, the reviewed ones. No badges. The app opens on Similar Photos at each launch, and never switches tabs by itself.
- Each tab keeps its own screens: a group open on one tab stays open while the User looks at the other.
- The gear that opens the Settings is in the navigation bar of both tabs.

### Similar Photos

- As today, but without the Reviewed section and the Delete button: the note on limited Access, the Scan's state with "Find Similar Photos" and "Checking for changes…", "No similar photos found", the partial mark, and the groups to review, newest first.
- Where no group is left to review and at least one is reviewed, it says "All groups reviewed", with a button that opens the Reviewed tab.
- Done and Keep All open the next group to review, or return to the list where none is left, as today.

### Reviewed

- The reviewed groups, newest first by their newest Photo, as the Reviewed section shows them today.
- The Delete button, "Delete N Photos", pinned at the bottom of the tab above the tab bar, where there is any Photo to delete. Where it waits for a Scan or a check, the line under it says why, as today. It opens the summary and the Deletion as today.
- A group opened here: Done and Keep All return to the Reviewed list. Toggling Keep makes it unreviewed, as today: its screen stays open, and once the User goes back it shows on the Similar Photos tab.
- Without a reviewed group: "No Reviewed Groups", and a line that the groups finished with Done or Keep All show here, ready to delete. Without Access, the same explanation as on the Similar Photos tab.

### Glossary

- Reviewed: the groups to review show on the Similar Photos tab, and the reviewed ones on the Reviewed tab, with the Delete button.

The User confirmed this shared understanding on 2026-12-05.
