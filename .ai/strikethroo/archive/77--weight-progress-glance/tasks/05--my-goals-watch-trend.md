---
id: 5
group: "goals-watch"
dependencies: [1]
status: "completed"
created: 2026-12-16
skills:
  - swiftui
complexity_score: 3
execution_profile: "standard-implementation"
---
# My Goals result and watch goal line name the trend weight

## Objective
Show the trend weight beside "to go" in My Goals' result section and on the Apple Watch's goal line, and round maintenance to 10 kcal in My Goals' footnote with one sentence saying progress is measured from the trend (C1, C17).

## Skills Required
SwiftUI (iOS, macOS, watchOS).

## Acceptance Criteria
- [ ] `HealthTracker/Settings/WeightGoalResultSection.swift`: recommendation line reads "4.6 kg to go from your trend weight of 79.6 kg, with 30 days left." and projection line "4.6 kg to go from your trend weight of 79.6 kg." (trend from `status.trendKilograms`; unchanged wording when it's `nil`).
- [ ] Footnote: maintenance through task 1's rounding helper, then "Progress is measured from your trend weight, which smooths out day-to-day changes." before "These numbers are estimates." (identifier `weightGoal.maintenanceFootnote` kept).
- [ ] `HealthTrackerWatch/WeightLogView.swift` passes `snapshot.trendKilograms` to `WeightGoalText.progress`, so the line reads "Trend 79.6 kg · 4.6 kg to go · by Mar 12"; the watch computes nothing else.
- [ ] `WeightGoalTests` assertions that match the result or footnote text are updated; evidence screenshots of My Goals' result and footnote are retaken by the existing `testEvidenceWeightGoal…` tests.
- [ ] `scripts/mac-vm/run.sh build` (builds the watch app with the iPhone app) is warning-free; `run.sh packages` passes.

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
Localised whole sentences with interpolation (`docs/ui-text.md` rule 14); weights via `weightUnit.format(kilograms:)`.

## Input Dependencies
Task 1: rounding helper, `WeightGoalText` trend option, `WatchSnapshot.trendKilograms`.

## Output Artifacts
Updated My Goals result/footnote and watch goal line.

## Implementation Notes
<details>
<summary>Guidance</summary>

- Plan 78 also edits `WeightGoalResultSection` (warnings); change only the "to go" lines and the footnote.
- Plan 82 also edits watch files; this is one argument in `goalText(_:)`.
- No new tests beyond updating existing assertions: the wording is covered by task 1's HealthCore tests.
</details>
