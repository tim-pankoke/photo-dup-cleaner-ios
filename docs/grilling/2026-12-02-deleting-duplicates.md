# Grilling session: deleting duplicates, in an app for everyone (2026-12-02)

## Starting brief

The User's requirement after using the app that spec 0001 built, in short:

- Deletion.
- Duplicates only, no similar photos.
- The Scan goes on when the app is in the background. Now it stops.
- After a Scan, the next launch shows the empty start screen, as if there were no Clusters. It should show a loading indicator while the app still checks, and the app should know the Clusters it already found.
- "Cluster" is not a good name.
- The app is more user-friendly and less technical.
- An app icon.
- The duplicate photos are shown from newest to oldest.

## Facts gathered

- **Spec 0001** is built: every ticket is closed. `docs/research/calibration.md` holds no finding yet.
- **The empty start screen**: at launch, the app reads every stored Analysis and computes the Distances and the Clusters anew, since spec 0001 stores no Clusters. Until that ends, `LibraryModel.showsEmptyState` is true, and the screen shows "No Clusters Yet".
- **The order now**: the list puts the Clusters newest first, by each Cluster's earliest Photo. Inside a Cluster, the Photos are in rank order, the Keeper first.
- **The icon**: the app has none. The project has no asset catalog.
- **Background and deletion**: `docs/research/background-scan-and-deletion.md`.

## Round 1

Q1 to Q11 were asked. The User answered Q2 first, and the answer changed the questions that hang on it.

| #  | Question                | Recommendation                                                                                  | Answer |
| -- | ----------------------- | ----------------------------------------------------------------------------------------------- | ------ |
| Q2 | What "only duplicates" means | Remove Similar completely; a duplicate is a copy of the same picture, not a second shot of it. | **No.** "Duplicate" was the wrong word. The User means very, very similar photos taken within about 2 minutes: 5 or 6 shots of one situation in a row, of which the best is kept and the rest deleted. This is close to today's Similar tier, which is too loose: it also groups photos that are not really the same. |

What the answer changes:

- The Similar tier is the core of the app, and has to get stricter. The score that picks the best shot stays.
- Q3 (what the iPhone showed), Q4 (the name) and Q6 (how to delete) are asked anew in round 2, as Q12 to Q18.
- Q1, Q5 and Q7 to Q11 are still open.

## Round 2

Q1, Q5 and Q7 to Q11 of round 1 were asked again, beside the new questions. "As recommended" means the recommendation in the same row.

| #   | Question                        | Recommendation                                                                                                                                                                       | Answer |
| --- | ------------------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------ | ------ |
| Q12 | When Photos belong together     | Every Photo is close to every other one in its group, under a stricter threshold, and taken within 2 minutes of the shot before it. No chains.                                          | as recommended |
| Q13 | Copies saved at any later time  | Still found, in the same list and without a tier. The filter by tier goes.                                                                                                            | as recommended |
| Q14 | The Similar threshold           | The User tries values on their library and sends numbers.                                                                                                                             | **0.18** |
| Q15 | Whether the Suggestion is right | None: the User's impression.                                                                                                                                                         | mostly right, so the score stays as it is |
| Q16 | The name for "Cluster"          | "Similar Photos" as the screen's title, Photo Group in the code and the glossary.                                                                                                     | as recommended |
| Q17 | How to delete                   | Review, then delete once: Done confirms a group, Keep All skips it, and one button deletes the rest of all reviewed groups, after a summary and with one alert of iOS. Groups not reviewed are never touched. No Dry Run. | as recommended |
| Q18 | Bursts                          | Out, if the User taps the shutter for each shot.                                                                                                                                     | the User taps: bursts stay out |
| Q1a | Scope                           | One spec.                                                                                                                                                                            | as recommended |
| Q1b | Audience                        | The User alone, in English, designed so that anyone could use it. No App Store.                                                                                                       | as recommended |
| Q5  | Technical details on the screens | None: no Distances, scores, confidence, rank or pairs. A group shows its Photos large, with a Keep badge, date, resolution, and a heart for favorites.                                | as recommended |
| Q7  | Space freed                     | Shown on iOS 27 and later, left out on iOS 26. The minimum stays iOS 26.0.                                                                                                            | as recommended |
| Q8  | Background                      | A Scan the User started with a tap goes on in the background. Where iOS ends it, it pauses and resumes when the app opens. No Scan overnight.                                          | as recommended |
| Q9a | At launch                       | The groups are stored and show at once, with a small "Checking for changes…" indicator. Deleting waits for that check. This reverses Q17 of the session on spec 0001.                  | as recommended |
| Q9b | New Photos                      | After the first Scan, the app checks for new Photos each time it opens, while it is open.                                                                                              | as recommended |
| Q10 | Newest to oldest                | Both: the groups by their newest Photo, and the Photos inside a group.                                                                                                                | as recommended |
| Q11 | The icon                        | A stack of photos, the front one with a checkmark. Four candidates to pick from.                                                                                                      | as recommended |

## Round 3

| #   | Question                     | Recommendation                                                                                                                                              | Answer |
| --- | ---------------------------- | ----------------------------------------------------------------------------------------------------------------------------------------------------------- | ------ |
| Q19 | The icon                     | Candidate A of four: fanned photos on blue, the front one a landscape with a green check badge.                                                              | as recommended |
| Q20 | What stays of the Calibration panel | A Settings screen with a "How similar" slider without numbers, and a switch to include screenshots. Everything else is fixed.                         | as recommended, **and** the settings for finding the best photo stay, under Advanced, with a button that resets to the predefined values |
| Q21 | Groups after Done or Keep All | A Reviewed section at the end of the list, where they can be reopened. A group whose Photos change comes back for review.                                   | as recommended |
| Q22 | Comparing the Photos of a group | A tap opens a Photo full-screen, a swipe goes to the next one, and Keep is set there too. In the grid, a checkmark on each Photo toggles Keep.            | as recommended |
| Q23 | The app's name on the Home Screen | Keep "Photo Dup Cleaner".                                                                                                                              | **"Photo Cleaner"** |
| Q24 | The button that starts a Scan | "Find Similar Photos"; while it runs, "Looking through your photos…".                                                                                       | as recommended |
| Q25 | After a cancelled Scan       | It waits for the User's tap. A Scan that iOS ended in the background resumes when the app opens; the app cannot tell a cancel in the Live Activity from that. | as recommended |

## Shared understanding

Confirmed by the User on 2026-12-02, with the points marked †, which were not asked one by one and were shown to the User with the question. They also confirmed the test approach: the same four levels as spec 0001, with one real deletion of generated Photos in the simulator.

### Scope

- One spec, 0002: stricter groups, review and deletion, the Scan in the background, the launch, new names, simpler screens, Settings, and the icon.
- The app is for the User alone, in English, iOS 26.0 and later, iPhone only, and designed so that anyone could use it.
- The name on the Home Screen becomes "Photo Cleaner". The repo, the target and the bundle ID stay.† iOS's request for Access names the app so too, and says "similar photos" in place of "duplicates".†

### Photo Groups

- **A Photo Group** replaces the Cluster, in the code as on the screens. There are no tiers, no filter by tier and no Near Misses.
- **Every Photo is close to every other** in its group: at a Distance under the similarity threshold, 0.18 by default.
- **What joins them**: each Photo was taken within 2 minutes of another of the group, or is a copy of one, at a Distance under 0.10, whenever it was saved. The 2 minutes and the 0.10 are fixed.†
- **Where Photos could be grouped in more than one way**, the closest pairs join first. A Photo is in one group at most.†
- **Suggestion**: the score stays as it is. Favorites are always Keepers, edited Photos rank ahead, and a group keeps at least one Photo.
- **Not in this spec**: bursts beyond their key photo, and videos.

### Review and deletion

- **Done** confirms a group's Keepers and opens the next group to review. **Keep All** keeps every Photo of it. Both move it to the Reviewed section at the end of the list, where it can be reopened.
- **A reviewed group whose Photos change** comes back for review. A group kept whole does too.
- **"Delete N Photos"** covers the Photos of every reviewed group that are not its Keepers, and nothing else. A summary comes first: how many Photos go and how many stay, that they go to Recently Deleted, and that with iCloud Photos they go from every device.† Then iOS asks once.
- **Right before deleting, the app reads the library again.**† A group with a Photo that is gone, was edited, or became a favorite since comes back for review, and nothing of it is deleted. No favorite is ever deleted.
- **If the User declines iOS's question**, nothing changes, and the groups stay reviewed.†
- **The space it frees** is shown on iOS 27 and later, as "about", and only once Recently Deleted is emptied.† On iOS 26, only the number of Photos is shown.
- **No Dry Run.**
- **Known limit**: iOS may never show its question for some 48 MP ProRAW Photos. The app then says that it waits for iOS, and the User has to launch it again.†

### Scan

- **"Find Similar Photos"** starts a Scan, which goes on when the User leaves the app. iOS shows its progress in a Live Activity.
- **Where iOS refuses or ends that**, the Scan pauses, keeps what it analyzed, and resumes when the app opens.
- **A check**: once a first Scan was complete, the app checks for new, edited and gone Photos each time it opens. It runs only while the app is open, and the screen may lock.†
- **A Scan cancelled in the app** waits for the User's tap, and no check runs until then.
- **No Scan overnight.**

### Launch

- **The Photo Groups are stored** and show at once, with "Checking for changes…" until they are compared with the library. "Delete" waits for that.
- **"No similar photos found"** shows only once the app knows it, after a complete Scan.

### Screens

- **Similar Photos**, the list: groups by their newest Photo, newest first, each with its number of photos and its date. Then the Reviewed section, and the Delete button.
- **A group**: its Photos large, newest first, each with a Keep checkmark, its date, its resolution, and a heart for a favorite. A tap opens a Photo full-screen, where a swipe shows the next one and Keep can be set. Full-screen loads the Original, as before.
- **No technical details**: no Distances, scores, confidence, ranks or pairs.
- **Counts**: "3,000 of 8,000 photos checked", and how many could not be checked. The count of Photos fetched from iCloud goes.†
- **Settings**: the "How similar" slider and the screenshots switch. Under Advanced: the four weights and "Prefer edited photos". "Reset to Defaults" resets every setting.†
- **The icon**: candidate A, as an Icon Composer document in `docs/specs/0002-app-icon/`, which a ticket moves into the app.

### Safety rules in the repo

- `make check` still fails on every way to change the library but deletion in the one place that does it.†
- The simulator cannot run a background Scan, so the tests cover it behind a protocol, and the User checks it on the iPhone: with the app in the background and with the iPhone locked, and how long it takes.
- The checklist in `docs/setup.md` gets the points that only real Photos show: whether 0.18 fits under the new rule, whether the Suggestion is right, and a first deletion of a few Photos.
