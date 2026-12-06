# Grilling session: the largest Photo Groups first, and a swipe to review (2026-12-06)

## Starting brief

The User's requirement after a Scan of a large library found thousands of Photo Groups to review: reviewing them one by one is slow, so let the User filter by group size, to review and delete the large groups first, since they have the biggest impact.

## Facts gathered

- **Spec 0004** is built and closed: each tab says under its title how many groups it lists, and the lists work while the app checks or scans.
- **The order today.** The Similar Photos tab lists the groups to review newest first, by their newest Photo, and the Reviewed tab the reviewed ones in the same order (`LibraryModel.photoGroupsToReview`, `reviewedPhotoGroups`). Nothing else orders or filters them.
- **What a row shows.** The day of the group's newest Photo, how many Photos it holds, as "8 photos", the mark where it changed since the User's Decision, and its thumbnails, the Keepers first with their Keep mark (`PhotoGroupRow`). The number of Photos is known for every group at once.
- **The storage of a Photo** is known only from iOS 27, and the app reads it only for the summary of a Deletion, for the Photos it deletes (`LibraryModel.reclaimableSpace()`).
- **Reviewing a group** takes opening it, then Done, which confirms the Keepers it shows, or Keep All. Both open the next group to review after it in the list's order, newest first, in place of the group's screen (`LibraryModel.nextPhotoGroupToReview(after:)`). Spec 0002 decided that the User confirms each group: groups not reviewed are never deleted from (spec 0002, Q17).
- **Nothing is deleted before the Delete button** on the Reviewed tab, its summary and iOS's own question; a reviewed group can be opened there and changed.
- **The Settings** keep what grouping and ranking take, and their Reset puts them back to their defaults (`Settings`, `SettingsStore`).

## Round 1

| #  | Question                               | Recommendation                                                                                                                                                       | Answer         |
| -- | -------------------------------------- | -------------------------------------------------------------------------------------------------------------------------------------------------------------------- | -------------- |
| Q1 | What a group's size means              | How many Photos it holds, as each row shows it. It is known for every group at once, and with one Keeper per group the most Photos means the most deleted. Not the Photos it would delete, and not the storage, which only iOS 27 knows, and which would take reading every Photo's size. | as recommended |
| Q2 | Sort or filter                         | Sort: an order "Most Photos" beside "Newest", largest first. Nothing is hidden, and no threshold is needed.                                                          | as recommended |
| Q3 | Where the choice is, and on which tab  | A button with a menu in the navigation bar of the Similar Photos tab, beside the gear. The Reviewed tab stays newest first.                                          | as recommended |
| Q4 | Whether the app remembers it           | Yes: it stays until the User changes it, across launches, as the Settings do.                                                                                        | as recommended |

## Round 2

| #  | Question                                    | Recommendation                                                                                                                                         | Answer                |
| -- | ------------------------------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------ | --------------------- |
| Q5 | Groups of the same size                     | Newest first among them, as today.                                                                                                                     | as recommended        |
| Q6 | The group Done and Keep All open next       | The next in the order shown: under "Most Photos", the next largest.                                                                                    | as recommended        |
| Q7 | Whether Reset in the Settings resets it     | No: the order is chosen in the list's menu, and is no setting.                                                                                         | as recommended        |
| Q8 | Scope                                       | Only the order, as a small spec 0005; a faster review, as Done from a row or for many groups at once, in a `/feature` of its own.                      | **The order, and a swipe on a row of the Similar Photos tab to Done or Keep All, without opening the group** |

## Round 3

| #   | Question                          | Recommendation                                                                                                                                                                  | Answer         |
| --- | --------------------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | -------------- |
| Q9  | Which swipe does what             | A swipe to the left: Done, as in Mail, where it deletes, since Done leaves the other Photos to delete. A swipe to the right: Keep All. Both move the group to the Reviewed tab. | as recommended |
| Q10 | A full swipe                      | It acts at once, as in Mail. Nothing is deleted before the Delete button, its summary and iOS's question, and the group can be opened on the Reviewed tab and changed.            | as recommended |
| Q11 | A swipe on the Reviewed tab       | None: to change a reviewed group, the User opens it, as today.                                                                                                                  | as recommended |

## Shared understanding

### Scope

- Spec 0005 does two things on the Similar Photos tab: it lists the groups to review largest first where the User chooses, and a swipe on a row reviews its group without opening it. What a Photo Group, a Decision, Reviewed and a Deletion are stays as specs 0002 to 0004 built them.

### The order

- A group's size is how many Photos it holds, as its row shows.
- A button in the navigation bar of the Similar Photos tab, beside the gear, opens a menu with two orders: **Newest**, the order of today and the default, and **Most Photos**, the largest groups first, and among groups of the same size the newest first. The menu marks the order chosen.
- The app remembers the order across launches until the User changes it. Reset in the Settings does not change it.
- The order holds wherever the tab lists the groups: at launch, while the app checks for changes, during and after a Scan, and as groups come and go.
- Done and Keep All on a group's screen open the next group to review in the order shown: under Most Photos, the next largest.
- The Reviewed tab stays newest first, without the button. The subtitle with the number of groups stays as it is.

### The swipe

- On a row of the Similar Photos tab, a swipe to the left offers **Done**, which confirms the Keepers the row shows, as Done on the group's screen does. A swipe to the right offers **Keep All**, which keeps all its Photos, as Keep All on its screen does.
- A full swipe acts at once; a shorter one shows the button, and a tap on it acts.
- The group then leaves the list for the Reviewed tab, and the numbers under the tabs' titles change, as after Done or Keep All on its screen. Nothing is deleted until the Delete button, its summary and iOS's own question.
- The rows of the Reviewed tab have no swipe: the User opens a reviewed group to change it, as today.

### Glossary

- **Photo Group** says that its size is how many Photos it holds, not the storage they take.

The User confirmed this shared understanding on 2026-12-06.
