# Grilling session: the look and feel of the design system (2026-12-07)

## Starting brief

The User's requirement: give the app the look and feel of its design system. Colors for light and dark in an asset catalog instead of the system blue and orange: accent #2B5FD0 / #6AA6FF, keep #157339 / #3DDC84, danger #C9281C / #FF6B5E, notice #9A5200 / #FFB340. The Keep mark in the keep green instead of the accent. A celebration for "All groups reviewed" and a finished Deletion, in the icon's yellow #FFD34D, with the count in large rounded numbers. Springs and haptics: the Keep mark pops on a toggle with a selection haptic; Done, Keep All and a full swipe give a success haptic and slide in the next group; the count under a tab's title animates as it changes. The tab titles in the rounded font. All of it works with Reduce Motion and Dynamic Type, and the app behaves exactly as it does now.

Cleaning up photos is a chore: the app should be clean, and fun to use.

## Facts gathered

- **The design system** behind the requirement was made from the app's SwiftUI code and its icon. Its colors each hold 4.5:1 against the backgrounds they are used on, in light and in dark, where the system's blue, red and orange do not on every one. The yellow #FFD34D is the sun of the icon's front card; the icon's check is #2FC66B, too light for a mark on a photo, so the Keep mark takes #157339 / #3DDC84.
- **No asset catalog.** The app sets no color of its own. The system blue is its tint: the Keep mark (`KeepCheckmark`, a white checkmark on the tint), the Done swipe (`.tint(.accentColor)`), buttons, links and the Scan's progress bar. The Delete button of the Reviewed tab is `.tint(.red)`; the Delete button of the summary and Reset in the Settings take the system red of the destructive role. "Changed since your choice" is `.orange`. The Keep All swipe is `.gray`.
- **No motion, haptic or font design** is set anywhere in the app: no animation, transition, sensory feedback or `fontDesign`.
- **Titles.** Each tab shows a large title, "Similar Photos" and "Reviewed", and under it how many groups it lists (`TabNavigationStack`, `.navigationSubtitle`). A large title collapses into an inline title as the list scrolls. The Photo Group screen ("6 photos"), Delete Photos, Settings, Advanced and the full-screen view have inline titles.
- **The next group.** Done and Keep All on a group's screen replace the tab's navigation path with the next group to review, or empty it, which returns to the list (`TabNavigationStack`, `LibraryModel.nextPhotoGroupToReview(after:)`). A swipe on a row reviews the group in the list, which opens nothing.
- **"All groups reviewed"** is a section of the Similar Photos list with the button "Go to Reviewed", shown where the app holds groups and none is left to review (`LibraryModel.showsAllPhotoGroupsReviewed`). It shows whenever the tab is in that state, at launch too.
- **The Deletion's result** is a label, "12 Photos Deleted", in the headline style, then "They are in Recently Deleted in Photos." (`DeletionResultView`). Nothing Deleted, Could Not Delete and Nothing to Delete are its other answers.
- **UI tests** run in the simulator's light appearance, and no test sets the appearance, Reduce Motion or a Dynamic Type size.

## Round 1

| #  | Question                        | Recommendation                                                                                                                                                                                           | Answer         |
| -- | ------------------------------- | -------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | -------------- |
| Q1 | Scope                           | One spec with all five parts: the colors, the green Keep mark, the rounded titles, the springs and haptics, and the two celebrations. They share the asset catalog and the screenshots, and none changes what the app does. | as recommended |
| Q2 | Which colors the catalog replaces | The four named: accent for the system blue, keep for the Keep mark, danger for the reds, notice for the orange. Backgrounds, text and the gray Keep All swipe stay iOS's, which adapt to Increase Contrast by themselves. | as recommended |
| Q3 | Which red controls take danger  | Every one the app draws: the Delete button of the Reviewed tab, Delete in the summary, Reset in the Settings. iOS's own question before a Deletion keeps iOS's red.                                         | as recommended |
| Q4 | Which titles are rounded        | Every title, large and inline, on every screen: a tab's large title collapses into its inline title as the list scrolls, so rounding only the large one would switch fonts mid-scroll.                    | as recommended |

## Round 2

| #   | Question                                        | Recommendation                                                                                                                                                                                                  | Answer             |
| --- | ----------------------------------------------- | --------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | ------------------ |
| Q5  | When the burst of "All groups reviewed" plays   | Once, right after Done, Keep All or a swipe reviews the last group. At launch or on a later visit, the section shows the yellow mark still.                                                                    | as recommended     |
| Q6  | Which count "All groups reviewed" shows         | How many groups the Reviewed tab lists, which is never 0 in that state. Not the Photos to delete, which is 0 where every group was kept whole.                                                                 | as recommended     |
| Q7  | On which result the Deletion's celebration plays | Only where iOS deleted the Photos: the number deleted in large rounded numbers over the burst. Nothing Deleted, Could Not Delete and Nothing to Delete stay as they are.                                       | as recommended     |
| Q8  | Further haptics                                 | Success as a Deletion's result shows Photos deleted, and error as it says Could Not Delete. None for a refused Keep mark, whose alert is enough, nor for a Scan ending.                                          | as recommended     |
| Q9  | Reduce Motion                                   | Fades: the Keep mark changes without its pop, the next group fades in instead of sliding, the burst shows still, the count changes without rolling. Haptics stay: they are no motion.                         | as recommended     |
| Q10 | Screenshots                                     | Each colored part and both celebrations in light and dark, and the celebrations once more at the largest accessibility text size. Haptics and springs show in no screenshot: their tests check the screen they end on. | **Light and dark, without the large-text screenshots** |
| Q11 | If iOS does not let the app animate the count in the navigation bar | It changes without the roll, and stays in the navigation bar. The rest of the spec does not wait on it.                                                                                   | as recommended     |
| Q12 | What "All groups reviewed" says with its count  | "All groups reviewed" stays the title, and under it the count in large rounded numbers over "groups on the Reviewed tab". VoiceOver reads them together.                                                       | as recommended     |

## Round 3

| #   | Question                         | Recommendation                                                                                                                                  | Answer         |
| --- | -------------------------------- | ----------------------------------------------------------------------------------------------------------------------------------------------- | -------------- |
| Q13 | Variants for Increase Contrast   | None: each of the four colors already holds 4.5:1 on the backgrounds it is used on, in light and dark, and iOS's own backgrounds and text still adapt. | as recommended |
| Q14 | A switch for the haptics         | None: they follow iOS's System Haptics setting, as Apple's apps do.                                                                             | as recommended |

## Glossary

- **Keep mark** and **Celebration** are new terms in `GLOSSARY.md`.

## Shared understanding

### Scope

- Spec 0006 gives the app the look and feel of its design system: its colors, the green Keep mark, rounded titles, springs and haptics, and two Celebrations. What the app does stays as specs 0001 to 0005 built it: no Photo Group, Decision, review, order or Deletion changes, and no text changes but the counts of the Celebrations.

### Colors

- An asset catalog in the app holds four colors, each for light and dark:
  - **accent** #2B5FD0 / #6AA6FF, the app's tint in place of the system blue: buttons, links, the Done swipe, the Scan's progress bar, and where iOS takes the tint;
  - **keep** #157339 / #3DDC84, the Keep mark's circle, with the checkmark white in light and #062A14 in dark;
  - **danger** #C9281C / #FF6B5E, every destructive control the app draws in place of the system red: the Delete button of the Reviewed tab, Delete in the summary, and Reset in the Settings; iOS's own question before a Deletion keeps iOS's red;
  - **notice** #9A5200 / #FFB340, "Changed since your choice" in place of the orange.
- A label on an accent or danger fill is white in light and dark navy (#0B1530 on accent, #2A0805 on danger) in dark, where the lighter color would not hold 4.5:1 against white.
- Backgrounds, text, the gray Keep All swipe and iOS's own controls, such as the switches in the Settings, keep iOS's colors.
- No variants for Increase Contrast.

### The Keep mark

- The Keep mark of a Keeper is a checkmark in a filled **keep** circle, with its white ring and shadow, wherever it shows: on a row's thumbnails, on the Photo Group screen, and in the full-screen view. The empty mark stays as it is.
- Toggling Keep makes the mark pop, a spring that grows it and lets it settle, with a selection haptic. A mark that stays, for a favorite or the last Keeper, does not pop, and its alert stays as it is.

### Titles

- Every navigation title, large and inline, on every screen, is set in the rounded design of the system font, at the size and weight iOS gives it, so a tab's large title and the inline title it collapses into match.

### Reviewing

- Done and Keep All on a group's screen, and a swipe that reviews a row, each give a success haptic.
- The next group that Done or Keep All opens slides in from the trailing edge, as a pushed screen does. Where none is left, the tab returns to its list, as today.
- The count under a tab's title rolls to its new number as it changes. Where iOS's navigation bar does not let the app animate it, it changes without the roll, and stays where it is.

### The Celebrations

- **All groups reviewed**: right after Done, Keep All or a swipe reviews the last group to review, the section shows a yellow (#FFD34D) burst around a checkmark, the title "All groups reviewed", and under it how many groups the Reviewed tab lists, in large rounded numbers, over "groups on the Reviewed tab"; then "Go to Reviewed", as today. The burst plays once. At launch, or on a later visit to the tab, the section shows the same without the burst playing.
- **A Deletion that deleted Photos**: the result shows the burst, the number of Photos deleted in large rounded numbers, "Photos Deleted" under it, and "They are in Recently Deleted in Photos.", with a success haptic. "Could Not Delete" gives an error haptic. Nothing Deleted, Could Not Delete and Nothing to Delete look as they do today.
- VoiceOver reads a count with its words, as "12 Photos Deleted" and "All groups reviewed, 37 groups on the Reviewed tab".
- The large numbers scale with Dynamic Type, as the large title does.

### Accessibility

- **Reduce Motion**: the Keep mark changes without its pop, the next group fades in instead of sliding, the burst shows still, and the count changes without rolling. The haptics stay.
- **Haptics** follow iOS's System Haptics setting; the app has no switch of its own.
- **Dynamic Type**: every text keeps its text style and scales.

### Tests

- The UI tests keep screenshots of each colored part and of both Celebrations, in light and in dark.
- Haptics and springs show in no screenshot: their tests check the screen they end on.
