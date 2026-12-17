---
id: 4
group: "welcome"
dependencies: [1, 2, 3]
status: "completed"
created: 2026-12-16
skills:
  - swiftui
  - swiftdata
complexity_score: 6
complexity_notes: "Two pages, a new section and the welcome chrome in one view; kept together because they share WelcomeView's step and snapshot state and splitting would leave a half-working welcome between tasks."
execution_profile: "standard-implementation"
---
# Welcome: Profile and Weight Goal pages, step count, Skip/Done

## Objective
Make the welcome finish goal setup (C3, D12, C23): a Profile page with Current Weight, a Weight Goal page with the result, Use This Goal and the Daily Goal, a step count, Skip Setup on the trailing side, Show Tips on the last page, and Skip/Done on the last button.

## Skills Required
SwiftUI and SwiftData (through HealthStore helpers only).

## Acceptance Criteria
- [ ] New `HealthTracker/Onboarding/WelcomeCurrentWeightSection.swift`: a "Current Weight" `NumberField` in the body weight unit, prefilled from the latest deduplicated weigh-in, with "From Apple Health, Dec 15" / "Logged Dec 15" below; saves on focus loss, Return and disappear using `OnboardingRules.currentWeightAction`: log → `WeightEntry.log`, correct → the logged entry's `update(kilograms:)`, both in `edit(undoManager:)` named "Log Weight". Never edits a Health-origin entry.
- [ ] Profile page (`WelcomeStep.profile`, title "Profile"): Current Weight section then `ProfileSettingsSection`.
- [ ] Weight Goal page: the line "Optional. You can change these later in Settings > My Goals.", `WeightGoalSettingsSection`, `WeightGoalResultSection`, the Daily Goal section without Goal History, then Show Tips with its footnote. The old contradictory top line is gone; Show Tips is gone from the intro (the `showTips` binding to `RootView` is unchanged).
- [ ] Each setup page shows "Step N of M" from `OnboardingRules.progress` (subtitle on iOS, caption in the button bar on the Mac), read by VoiceOver.
- [ ] Skip Setup is in the trailing toolbar position on iPhone/iPad and keeps Escape on the Mac.
- [ ] The last button reads Skip or Done from `OnboardingRules.finishTitle`, using a snapshot taken when the goal pages first appear (profile, latest weigh-in, weight goal, today's daily goal) compared with live queries.
- [ ] No writes other than `WeightEntry.log`/`update`, `UserProfile.update`, `WeightGoal.set`/`clear`, `CalorieGoal.set`.
- [ ] `scripts/mac-vm/run.sh build` passes warning-free (exit 75: note and rely on CI).

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
`HealthTracker/Onboarding/WelcomeView.swift`, the new section file, `TrendLoader.deduplicated` for the latest weigh-in. iOS `navigationSubtitle` (or equivalent available on iOS 27) for the step count.

## Input Dependencies
Task 1 (rules), task 2 (date rows inside reused sections), task 3 (result section and warnings). Plan 69 merged (history-less Daily Goal section).

## Output Artifacts
The new welcome flow, tested in task 6 and documented in task 7.

## Implementation Notes
<details>
- `weightGoalStatus` stays `@State` in `WelcomeView`; pass it to the result and Daily Goal sections as `MyGoalsSettingsView` does.
- The status loads on first appear without the debounce (existing behaviour when `status == nil`), so the weight logged on the Profile page is in the trend.
- On the Mac the sheet is 520×440; the pages scroll inside it.
- Track "logged this visit" with the logged entry's `persistentModelID` in `@State`; if the entry was deleted (undo), treat as not logged.
</details>
