---
id: 5
group: "ui-tests"
dependencies: [4]
status: "completed"
created: 2026-12-09
skills:
  - xcuitest
complexity_score: 5
execution_profile: "standard-implementation"
---
# New gate and evidence tests for Settings and My Goals

## Objective
Prove the new structure with gate tests (pane order, My Goals order, saving on leave, warning repeats, Set a Goal links, About and Backup & Restore). Capture the evidence screenshots the PR needs.

## Skills Required
XCUITest, including the project's evidence-test conventions.

## Acceptance Criteria
- [x] New `HealthTrackerUITests/SettingsTests.swift` (gate):
  - the root rows (iOS) or tabs (Mac) exist in order: My Goals, Reminders (iOS only), Units, Apple Health, Backup & Restore, About. Check the order by frame `minY` (iOS) or `minX` (Mac).
  - About shows `settings-version` and `settings-icloud-off` and opens Food Data Sources. Backup & Restore shows `data-export-backup` and, in Debug, the Developer section.
  - Today's `today-set-goal` and Trends' `trends-set-goal` open My Goals (`goal-value` appears without choosing a pane). On the Mac, also with Settings already open on Units.
- [ ] `WeightGoalTests` additions (gate, with the existing `-seed-weight-goal`-style seed):
  - My Goals order by frame `minY`: a `profile.*` control < `weightGoal.goalField` < `weightGoal.result` < `goal-value` < `goal-history-row` (scroll as needed and compare positions in the form's coordinate space, or reveal each in turn and check the visible order).
  - `dailyGoal.header` reads "Daily Calorie Goal".
  - a recommendation with a floor warning: `weightGoal.warning` exists before Use This Goal; after it, no `weightGoal.warning`, and `dailyGoal.warning` exists. Projection (no target date): no `weightGoal.warning`.
  - type a new Daily Goal and Goal Weight without Return, leave the pane (Back on iOS, Units tab on the Mac), come back, and check both values were kept.
- [x] `testEvidence…` tests (one launch per seed, `setAppearance(_:in:)` for light and dark, larger text via launch argument for My Goals on iOS) attach screenshots of: the Settings root (iOS) or tab bar (Mac); My Goals empty, with a recommendation and floor warning, with a projection, and with what's missing; Units; Apple Health; Backup & Restore; About; Reminders (iOS).
- [x] `.github/scripts/ui-test-selection.sh --check` reports no warning for the new class.
- [ ] Verification: `scripts/mac-vm/run.sh ios --changed` and `macos --changed` pass; `--evidence` produces the screenshots. Exit 75 = rely on CI.

## Technical Requirements
README "UI test selection" conventions: evidence tests take screenshots only, are named `testEvidence…`, and never relaunch just to change the colour scheme.

## Input Dependencies
Task 4: the shared `openSettings(_:in:)`/`closeSettings(in:)` helpers. Tasks 1–3: identifiers.

## Output Artifacts
`SettingsTests.swift`, the additions to `WeightGoalTests.swift`, and screenshot attachments for the PR.

## Implementation Notes
<details>
<summary>Details</summary>

Testing rules (from the generator): write a few tests, mostly integration. Test critical workflows and integration points; don't test framework behaviour, trivial getters or static configuration; combine related scenarios; no per-CRUD tests.

- Look at `WeightGoalTests.swift` for the seed launch arguments, `captureSettings`, `reveal` and `attachSettingsScreenshot`. Reuse them for the evidence.
- Look at `HealthTrackerApp`/`UITestSeed+WeightGoal.swift` for the available seeds (goal with target date, projection, little data). For the "empty" My Goals, launch without a seed.
- The `ui-test-selection.sh` map: `HealthTracker/Settings/` maps to `all`. Check how `all` and the class list are built (it may list classes explicitly; if so, add `SettingsTests`). Run `bash .github/scripts/ui-test-selection.sh --check`.
- On the Mac, the Settings window screenshot is `app.windows["com_apple_SwiftUI_Settings_window"]`.
- Keep each test under 5 minutes. Split the evidence per seed.
- Look at the screenshots afterwards: if the Mac My Goals tab is cramped, adjust the frame height in `SettingsView` (task 1's file) and note it.
</details>
