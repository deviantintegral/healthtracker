---
id: 1
group: "logging"
dependencies: []
status: "completed"
created: 2026-12-22
skills:
  - swiftui
  - xcuitest
complexity_score: 5
execution_profile: "standard-implementation"
---
# One + Menu for Today and the Log

## Objective
Make + offer Add Food, Quick Calories and New Meal on Today and in the Log.

## Skills Required
swiftui, xcuitest

## Acceptance Criteria
- [ ] + on both screens is a menu: Add Food to ‹meal›, Quick Calories…, New Meal…, in that order, and each opens its sheet for the right meal.
- [ ] File > Add Food to ‹Meal›… is enabled on Today on the Mac.
- [ ] `newMealButton` is gone.
- [ ] `TodayTests`, `LogDayTests`, `QuickCaloriesTests`, `EmptyMealsTests` and `SmokeTests` pass on a Mac VM.

## Technical Requirements
`HealthTracker/Log/LogView.swift` (toolbar, `newMealButton`, `addMenu`, `addFoodTarget`, `.focusedSceneValue(\.logAddFood, …)`), `HealthTracker/Onboarding/ScreenTips.swift`, UI tests that press `add-meal` on Today.

## Input Dependencies
None.

## Output Artifacts
The shared menu.

## Implementation Notes
<details>
<summary>Guidance</summary>

- Quick Calories…: `sheet = .quickCalories(addFoodTarget)`, `flame` symbol, identifier `log-quick-calories`. Use the wording the Log's other quick calories items use if it fits the menu.
- Today keeps its single tip on its figures, so `LogTip` stays on the Log's menu only. Update `LogTip`'s text if it's now incomplete.
- Check `selectedPasteTarget ?? addFoodTarget` in `.onNewItem(.quickCalories…)` and keep the Mac menu command's behaviour.
- Update comments that say Today's + is New Meal, or that the File command is the Log's only.
- Write a few tests, mostly integration: custom rules and critical flows only. Extend an existing test rather than adding an app launch. Never relaunch only to change the colour scheme (`setAppearance(_:in:)`). Screenshot-only tests are named `testEvidence…`.
- Follow `CLAUDE.md` and `docs/ui-text.md`: curly apostrophes, Canadian English, no build warnings. A view whose control sets presentation state must read it (`.observes(…)`).
- Linux can't build app code. Check with `scripts/mac-vm/run.sh build` and the named UI test classes; exit 75 means no VM, so say it's untested.
- Never mention recordings, transcripts, or who gave the feedback, in code, commits or docs.
</details>
