---
id: 2
group: "settings-ui"
dependencies: []
status: "completed"
created: 2026-12-16
skills:
  - swiftui
complexity_score: 4
execution_profile: "standard-implementation"
---
# Optional Birth Date and Target Date rows

## Objective
Replace the Birth Date and Target Date toggles (and their "Date" rows) with one optional row each that saves only when the user picks a date (C16), so no made-up date reaches the store.

## Skills Required
SwiftUI on iOS and macOS.

## Acceptance Criteria
- [ ] New `HealthTracker/Settings/OptionalDateRow.swift`: unset shows the label and an Add button; set shows the formatted date; tapping either opens a picker (sheet with wheel `DatePicker`, Cancel and Done on iPhone/iPad; popover with a field-style picker and Done on the Mac, Done = Return, Cancel = Escape) that writes only on Done, and offers Remove Birth Date / Remove Target Date when a date is set.
- [ ] `ProfileSettingsSection` uses it for Birth Date (range up to today, draft starts 30 years ago); writes only through `UserProfile.update` in `edit(undoManager:)` named "Update Profile". `defaultBirthDate` and the toggle binding are gone.
- [ ] `WeightGoalSettingsSection` uses it for Target Date (from tomorrow; a past saved date stays selectable; draft starts 90 days out); writes only through `WeightGoal.set` named "Set Weight Goal". The `hasDate` toggle path is gone; the goal weight field's save logic is unchanged.
- [ ] No row is labelled "Date". Accessibility identifiers are stable (`profile.birthDate`, `weightGoal.targetDate`, plus `…Add`, `…Done`, `…Remove`) for task 6.
- [ ] Builds warning-free: `scripts/mac-vm/run.sh build` passes (exit 75: note it and rely on CI).

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
SwiftUI `DatePicker`, `.sheet`/`.popover`, `#if os(iOS)`. Follow `docs/ui-text.md` for labels.

## Input Dependencies
None.

## Output Artifacts
`OptionalDateRow` and updated Profile and Weight Goal sections, used on My Goals and the welcome (task 4) and tested in task 6.

## Implementation Notes
<details>
- The row holds no stored value: it gets `value: Date?`, a `range`, a `draftDefault`, and `onSave: (Date?) -> Void`. Keep the draft date in `@State` inside the picker only.
- Target date removal calls `WeightGoal.set` with the saved goal kg (not re-rounded) and `targetDay: nil`, mirroring the current `save()`; reuse its "unchanged → no write" guard.
- Keep the `onChange(of: savedGoal)` refresh so undo/sync updates the row.
- Existing UI tests that tap `weightGoal.targetDateToggle` / `profile.birthDateToggle` are updated in task 6; don't leave dead identifiers.
</details>
