---
id: 10
group: "app-display"
dependencies: [5, 9]
status: "completed"
created: 2026-12-09
skills:
  - swiftui
  - watchos
complexity_score: 4
execution_profile: "standard-implementation"
---
# Today Weight Goal row and Apple Watch goal line

## Objective
Show the goal's progress on Today (a row in `DaySummarySections`, Today only, and the Today inspector) and on the watch's weight screen.

## Skills Required
SwiftUI (iOS, macOS, watchOS).

## Acceptance Criteria
- [ ] A "Weight Goal" row in `DaySummarySections` on Today only (not Trends' read-only day summaries) shows weight to go and date, or Goal Reached; hidden with no goal. The Today inspector shows the same text.
- [ ] The watch's `WeightLogView` shows a line next to `LatestWeightLine` such as "2.4 kg to go · Mar 12" (or Goal Reached) from the snapshot; hidden when the fields are nil. The watch computes and writes nothing.
- [ ] Accessibility identifiers for task 11.
- [ ] Mac VM: `scripts/mac-vm/run.sh build` passes (the iPhone build includes the watch app), or exit 75 noted.

## Technical Requirements
`HealthTracker/Today/`, `HealthTracker/Sections/`, `HealthTracker/Inspector/`, `HealthTrackerWatch/WeightLogView.swift`. The watch links HealthCore only.

## Input Dependencies
Tasks 5 and 9 (shared formatter).

## Output Artifacts
Goal display on Today and the watch.

## Implementation Notes
<details>
- Reuse task 9's formatter.
</details>
