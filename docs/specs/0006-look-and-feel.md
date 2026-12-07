# Spec 0006: The Look and Feel: Colors, Motion and Celebrations

## Problem Statement

Cleaning up a photo library is a chore that nobody looks forward to. Specs 0001 to 0005 made the app do the job: it finds the Photo Groups, suggests the Keepers, lets the User review them fast and deletes the rest in one Deletion. It looks like any app made of iOS's defaults, though, and it feels the same:

- **The colors say little.** The Keep mark is the same system blue as every button, so "this Photo stays" looks like "tap here". The system blue, red and orange fall below 4.5:1 contrast on some of the backgrounds they sit on.
- **Nothing answers the User's work.** A toggle, a review or a swipe changes the screen without a sound, a haptic or a motion, and the end of the chore, the last group reviewed or the Photos deleted, passes as a line of text.

## Solution

The app takes the look and feel of its design system, without changing what it does:

- **Four colors of its own**, for light and dark: an accent for its buttons and links, a green for the Keep mark, a red for deleting, an orange for what is worth a look. Each holds 4.5:1 on the backgrounds it is used on.
- **A green Keep mark** that pops when the User toggles it, with a light tick of the haptic engine.
- **Rounded titles** on every screen.
- **Reviewing that answers**: Done, Keep All and a swipe give a success haptic, the next group slides in, and the count under the tab's title rolls to its new number.
- **Two Celebrations** in the icon's yellow: right after the last group to review is reviewed, and when a Deletion deleted Photos, each with its count in large rounded numbers.

All of it follows Reduce Motion, Dynamic Type and iOS's setting for haptics. The decisions are in `docs/grilling/2026-12-07-look-and-feel.md`.

## User Stories

### Colors

1. As the User, I want the app's buttons, links, the Done swipe and the Scan's progress bar in the app's own blue, so that what I can act on reads as the app's.
2. As the User, I want the app's blue lighter in dark mode, with dark labels on it, so that it reads as well at night as by day.
3. As the User, I want every red button the app draws, the Delete button of the Reviewed tab, Delete in the summary and Reset in the Settings, in the app's own red, so that deleting and resetting look alike and stand out.
4. As the User, I want iOS's own question before a Deletion to keep iOS's look, so that I recognise it as iOS asking.
5. As the User, I want "Changed since your choice" in the app's own orange, so that it reads clearly as worth a look, not as an error.
6. As the User, I want every text in the app's colors to hold at least 4.5:1 contrast on the background it sits on, in light and dark, so that I can read it in any light.
7. As the User, I want the backgrounds, the text, the gray Keep All swipe and iOS's own controls, such as the switches in the Settings, to keep iOS's colors, so that the app still feels like iOS and follows Increase Contrast where iOS does.

### The Keep mark

8. As the User, I want the Keep mark of a Keeper as a checkmark in a filled green circle, so that "this Photo stays" looks different from a button.
9. As the User, I want the green Keep mark on a row's thumbnails, on the Photo Group screen and in the full-screen view alike, so that I learn it once.
10. As the User, I want the empty Keep mark of a Photo that is not a Keeper to stay as it is, an empty circle with its white ring, so that I still see which Photos go.
11. As the User, I want the Keep mark to keep its white ring and shadow, so that it reads on a white sky and on a dark Photo.
12. As the User, I want the Keep mark to pop as I toggle it, growing and settling with a spring, so that I see my tap land.
13. As the User, I want a light tick of the haptic engine as I toggle Keep, so that I feel my tap land without looking.
14. As the User, I want a Keep mark that stays, for a favorite or the last Keeper, not to pop, and its alert to stay as it is, so that nothing suggests it changed.

### Titles

15. As the User, I want every title in the app, large and inline, in the rounded design of the system font, so that the app has a friendly voice of its own.
16. As the User, I want a tab's large title and the inline title it collapses into as I scroll to match, so that the font does not switch mid-scroll.
17. As the User, I want the titles at the size and weight iOS gives them, following Dynamic Type, so that only their design changes.

### Reviewing

18. As the User, I want a success haptic when Done or Keep All on a group's screen reviews it, so that I feel a group done.
19. As the User, I want a success haptic when a swipe on a row reviews its group, a full swipe or a tap on its button, so that the list answers as the screen does.
20. As the User, I want the next group that Done or Keep All opens to slide in from the trailing edge, as a screen pushed onto the list does, so that I see that I moved on.
21. As the User, I want the tab to return to its list, as today, where no group is left to review, so that I land where the Celebration is.
22. As the User, I want the count under a tab's title to roll to its new number as it changes, so that I watch my progress add up.
23. As the User, I want the count to change without the roll, where iOS's navigation bar does not let the app animate it, and to stay where it is, so that the rest of the look does not wait on it.

### The Celebration of the last review

24. As the User, I want a Celebration right after I review the last group to review, by Done, Keep All or a swipe, so that finishing the chore feels like finishing.
25. As the User, I want it to show a yellow burst around a checkmark, the title "All groups reviewed", and under it how many groups the Reviewed tab lists, in large rounded numbers, over "groups on the Reviewed tab", so that I see what I got done.
26. As the User, I want "Go to Reviewed" under it, as today, so that the next step is one tap away.
27. As the User, I want the burst to play once, right after that review, and the section to show the same without the burst playing at launch or on a later visit to the tab, so that it stays a reward and not a decoration.
28. As the User, I want the count never to read 0, since in that state the Reviewed tab lists at least one group, so that the Celebration never celebrates nothing.

### The Celebration of a Deletion

29. As the User, I want a Celebration when a Deletion deleted Photos: the burst, the number of Photos deleted in large rounded numbers, "Photos Deleted" under it, and "They are in Recently Deleted in Photos.", so that the payoff of the chore is visible.
30. As the User, I want a success haptic as that result shows, so that I feel it done.
31. As the User, I want an error haptic as the result says "Could Not Delete", so that I notice something went wrong.
32. As the User, I want "Nothing Deleted", "Could Not Delete" and "Nothing to Delete" to look as they do today, without a Celebration, so that only a real result is celebrated.
33. As the User, I want the line on groups that came back for review to stay under the result, as today, so that I still learn what changed.

### Accessibility

34. As a VoiceOver user, I want a count read with its words, as "12 Photos Deleted" and "All groups reviewed, 37 groups on the Reviewed tab", so that the large number makes sense spoken.
35. As a VoiceOver user, I want the Keep mark still read as "Keep", selected where the Photo stays, so that its new color changes nothing I hear.
36. As a User with Reduce Motion on, I want the Keep mark to change without its pop, the next group to fade in instead of sliding, the burst to show still and the count to change without rolling, so that nothing moves that I asked not to move.
37. As a User with Reduce Motion on, I want the haptics to stay, so that I still feel my taps.
38. As a User who turned off System Haptics in iOS's Settings, I want the app to give none, so that it respects the choice I made for every app.
39. As a User of a large text size, I want the large numbers to scale with Dynamic Type, as the large title does, and every other text to keep its text style, so that the Celebrations stay readable and fit.

### What stays

40. As the User, I want everything the app does to stay as specs 0001 to 0005 built it, the Scan, the Photo Groups, the Suggestions, the Decisions, the review, the order and the Deletion, so that only the look and feel change.
41. As the User, I want no text to change but the counts the Celebrations add, so that the app says what it said.

## Implementation Decisions

### Colors

- **An asset catalog** in the app target holds four named colors, each with a light and a dark value:

  | Color  | Light   | Dark    | Where                                                                                                |
  | ------ | ------- | ------- | ---------------------------------------------------------------------------------------------------- |
  | accent | #2B5FD0 | #6AA6FF | the app's accent color, the tint of every view: buttons, links, the Done swipe, the progress bar     |
  | keep   | #157339 | #3DDC84 | the filled circle of the Keep mark                                                                   |
  | danger | #C9281C | #FF6B5E | every destructive control the app draws: the Delete button of the Reviewed tab, Delete in the summary, Reset in the Settings |
  | notice | #9A5200 | #FFB340 | "Changed since your choice"                                                                          |

- **The accent is the app's accent color** by build setting, so iOS tints every control with it, as it tints them with the system blue today.
- **Labels on a fill**: white on accent, keep and danger in light; in dark, where the lighter fills would not hold 4.5:1 against white, #0B1530 on accent, #062A14 for the Keep mark's checkmark, and #2A0805 on danger. They are colors of the catalog too.
- **Destructive controls** take danger explicitly, as the system red of the destructive role does not follow the tint. iOS's own question before a Deletion keeps iOS's red; the Stand-in that imitates it keeps it too.
- **Everything else stays iOS's**: backgrounds, text, the gray Keep All swipe, the switches in the Settings, alerts and sheets. No variant for Increase Contrast.

### The Keep mark

- **The Keep mark of a Keeper** is a checkmark in a filled keep circle, with its white ring and shadow as today. It is the one view on a row's thumbnails, on the Photo Group screen and in the full-screen view, so the change holds everywhere at once.
- **The pop**: as the User toggles Keep and the mark changes, it springs, growing a little and settling. A toggle that the model refuses leaves the mark as it is, so it does not pop.
- **The tick**: a selection haptic as the mark changes, driven by the change of the mark, so that a refused toggle gives none.

### Titles

- **Every navigation bar** of the app sets its large and inline titles in the rounded design of the system font, at the text styles iOS uses for them, so they follow Dynamic Type. It is set once, for the whole app, before the first screen shows.

### Reviewing

- **A success haptic** follows each review: Done and Keep All on a group's screen, and each swipe action, full or tapped. It is driven by the review, so a review that the model does not make gives none.
- **The next group** that Done or Keep All opens comes in as a pushed screen does, from the trailing edge, in place of the reviewed group's screen. Where none is left, the tab returns to its list, as today.
- **The count under a tab's title** rolls to its new number, as SwiftUI's numeric text transition does, where the navigation bar's subtitle takes it. Where it does not, the count changes as it does today, and stays in the navigation bar.

### The Celebrations

- **One view** draws both: a yellow (#FFD34D, the sun of the icon, a fifth color of the catalog, the same in light and dark) burst of rays around a disc with a checkmark, a count in large rounded numbers, and its words under it. The checkmark on the yellow is #14132B in light and dark. The large numbers use the rounded design at the size of the large title, and scale with Dynamic Type.
- **All groups reviewed**: the section of the Similar Photos tab becomes the Celebration: the burst, the title "All groups reviewed", the number of groups the Reviewed tab lists over "groups on the Reviewed tab", and the button "Go to Reviewed", as today. It shows where it shows today (`showsAllPhotoGroupsReviewed`).
- **When the burst plays**: the Library Model knows whether the last review just ended the groups to review: a review by Done, Keep All or a swipe that leaves none to review starts the Celebration; a launch, a Check, a Scan or a Deletion that leaves none does not, nor does a visit to the tab. The burst plays once when it starts. The section otherwise shows the burst still.
- **A Deletion that deleted Photos**: its result becomes the Celebration: the burst, the number of Photos deleted over "Photos Deleted", and "They are in Recently Deleted in Photos.", with a success haptic. "Could Not Delete" gives an error haptic and looks as today. "Nothing Deleted" and "Nothing to Delete" look as today. The line on groups sent back for review stays under each.
- **VoiceOver** reads a Celebration's count and words as one: "12 Photos Deleted", "All groups reviewed, 37 groups on the Reviewed tab". The UI tests find the result and the section as they do today.

### Accessibility

- **Reduce Motion**: the Keep mark changes without the pop, the next group comes in with a fade instead of the slide, the burst shows still, and the count changes without the roll.
- **Haptics** use SwiftUI's sensory feedback, which follows iOS's System Haptics setting. The app has no setting of its own for them.
- **Dynamic Type**: every text keeps its text style.

### Glossary

- **Keep mark** and **Celebration** are new terms.

## Testing Decisions

A good test drives the app from outside and asserts what the User sees, as in specs 0001 to 0005. Where the screen cannot tell two states apart, the test goes one seam down, to the Library Model.

1. **The screens, with XCUITest on the Stand-ins.** Each story with a surface on the screen has a UI test that keeps a screenshot, in light and in dark (the device's appearance, set by the test):
   - the Similar Photos tab with a group changed since its Decision, and the Reviewed tab with the Delete button: the accent, the notice and the danger colors, and the rounded titles, large and, after a scroll, inline;
   - the Photo Group screen with Keepers and Photos that are not, and the full-screen view: the green Keep mark and the empty one; the mark after a toggle;
   - the summary of a Deletion, with its Delete button;
   - the Settings, with Reset;
   - the Celebration of the last review, after the last group is reviewed on its screen and by a swipe, and on a relaunch in that state;
   - the Celebration of a Deletion that deleted Photos, and the results Nothing Deleted and Could Not Delete as they are.
   Haptics and springs show in no screenshot: the tests check the screen that a toggle, a review and a swipe end on, as the tests of specs 0002 and 0005 do. A test that the Keep mark stays "Keep", selected or not, holds as it is.
   Prior art: `PhotoGroupScreenTests`, `ReviewingTests`, `SwipeToReviewTests`, `DeletingTests`, `TabsTests`, `SettingsTests`, `FullScreenViewTests`, with their query files.
2. **The Library Model, with Swift Testing in `Core`.** The Celebration of the last review starts after Done, Keep All and a review by swipe of the last group to review; it does not start at launch on a store in that state, after a Check, a Scan or a Deletion that leaves none to review, nor after a review that leaves one. Prior art: `ReviewingTests`.
3. **No test of the haptics or the springs of their own**: they hang on the changes the tests above check, a toggle, a review and a Deletion's result, and the review of each ticket checks them, with Reduce Motion.

## Out of Scope

- The design system's backgrounds, text colors and gray, and colors for Increase Contrast.
- Changing the app icon.
- Haptics for a refused Keep mark or for a Scan that ends; a switch for the haptics in the app.
- A Celebration for anything but the last review and a Deletion that deleted Photos.
- Any change to what the app does, or to its text but the Celebrations' counts.
- Screenshots at the accessibility text sizes.

## Further Notes

- The colors come from the app's design system, made from its SwiftUI code and its icon: the accent, keep, danger and notice values each hold 4.5:1 on the backgrounds they are used on, in light and dark; the system blue, red and orange do not on every one. The yellow is the sun of the icon's front card.
- Cleaning up photos is a chore: the look should stay out of the way of the Photos, and the motion, the haptics and the Celebrations should make the work feel short and done.
