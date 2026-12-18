---
id: 5
group: "trends-views"
dependencies: [1, 2, 3, 4]
status: "completed"
created: 2026-12-16
skills:
  - swiftui
  - swift-charts
complexity_score: 4
execution_profile: "standard-implementation"
---
# Trends charts: draw the clamped start, the new weight axis and the goal edge label

## Objective
Draw what HealthCore decided: the x-axis starts at the report's chart start with only visible marks, and the weight chart uses the range-aware y-axis with a Goal Weight edge label when the goal is left out.

## Skills Required
SwiftUI and Swift Charts.

## Acceptance Criteria
- [x] `TrendReport.chartDomain` (view extension) starts at the report's chart start; each of the three charts draws only points whose bucket is in `visibleBuckets`.
- [x] `WeightYScale` uses the new axis range. When the goal is left out, no goal `RuleMark` is drawn; a label "Goal Weight \(formatted weight)" with an `arrow.down` / `arrow.up` SF Symbol is pinned to that edge of the plot, in the goal colour, identifier `trends.weightGoalEdge`, VoiceOver "Goal Weight 75.0 kg, below the chart" (or "above the chart"), arrow hidden from VoiceOver.
- [x] `TrendsContent` observes the earliest meal (a `@Query` sorted by `timestamp`, `fetchLimit` 1) and folds its timestamp into `reloadKey`.
- [x] No build warnings: `scripts/mac-vm/run.sh build` passes (exit 75: leave to CI and say so).

## Technical Requirements
`HealthTracker/Trends/TrendCards.swift`, `HealthTracker/Trends/TrendsView.swift`.

## Input Dependencies
Tasks 1 and 3 (visible buckets in loaded reports), task 2 (axis range and edge), task 4 (same file, landed first to avoid conflicts).

## Output Artifacts
Charts that start at the data and a weight chart with detail on Week and Month; identifier `trends.weightGoalEdge` for task 6.

## Implementation Notes
<details>
<summary>Details</summary>

- Plan 79 "Views: drawing the clamp and the axis" and "Loader and reload".
- Pin the edge label with `.chartOverlay` (using `proxy.plotFrame`) or a `.chartPlotStyle` overlay aligned `.bottomTrailing` / `.topTrailing`; it must not be clipped by the plot.
- `@Query` with a limit: build a `FetchDescriptor<Meal>` with `sortBy` and `fetchLimit = 1` in `TrendsContent.init`, as the other queries are set there.
- Keep chart accessibility summaries unchanged.
</details>
