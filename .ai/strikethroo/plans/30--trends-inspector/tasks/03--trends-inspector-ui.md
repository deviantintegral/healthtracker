---
id: 3
group: "app-ui"
dependencies: [1, 2]
status: "completed"
created: 2026-12-06
skills:
  - swiftui
  - swift-charts
complexity_score: 6
complexity_notes: "One feature across TrendsView, TrendCards, a new inspector view and the day commands; it follows existing patterns (Log inspector, DayCommands), so it stays one task."
execution_profile: "standard-implementation"
---
# Trends inspector: clicked day or week, Previous and Next

## Objective
Show the clicked Trends day's details, or a week's averages, in the shared inspector on Mac and regular-width iPad (#92).

## Skills Required
SwiftUI inspector and Swift Charts overlays.

## Acceptance Criteria
- [ ] `TrendsView` owns the inspector (moved from `SectionView`) and one `inspected: TrendBucket?` shared by the three cards; cleared when the range changes.
- [ ] Click (Mac) or tap (regular-width iPad) on any chart sets it; hover/tap readouts unchanged; iPhone and compact iPad unchanged.
- [ ] Each card draws a distinct rule mark at the inspected bucket while the inspector is shown.
- [ ] Day bucket: `InspectorPane` titled with the day, `DaySummarySections` for that day, and a Weight section from `report.weight.selection(for:)`.
- [ ] Week bucket: "Week of …", average eaten, budget and goal (`CaloriePoint`), macros (`MacroPoint`, "≥" where incomplete) and weight (`WeightSelection`).
- [ ] Previous and Next buttons (VoiceOver labels "Previous Day/Week", "Next Day/Week") step through `report.buckets`; View > Previous Day/Next Day/Go to Today (⌘[, ⌘], ⇧⌘T) also step the Trends inspector, with no new shortcut.
- [ ] No `Binding(get:set:)` is published as a focused value or inspector binding.
- [ ] README's Trends section gets one sentence.
- [ ] macOS and iOS builds are warning-free on the Mac VM or CI.

## Technical Requirements
`HealthTracker/Trends/*`, `HealthTracker/Sections/SectionView.swift`, `HealthTracker/Log/DayNavigation.swift`, README.md.

## Input Dependencies
Task 1 (`inspectedBucket`, `bucket(before:)`, `bucket(after:)`), task 2 (`DaySummarySections`).

## Output Artifacts
Accessibility identifiers for UI tests: `inspector-title`, `trends-inspector-previous`, `trends-inspector-next`, `trends-inspector-nothing-logged`.

## Implementation Notes
<details>
Read #194's diff in `SectionInspector.swift` first. Keep aggregation in HealthCore; views only draw `TrendReport`. Apply `sectionInspector` outside the per-range `.id` so the column isn't rebuilt on each range change.
</details>
