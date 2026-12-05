---
id: 1
group: "generator"
dependencies: []
status: "completed"
created: 2026-12-05
skills:
  - swiftdata
complexity_score: 3
---
# Shared demo data generator

## Objective
Move the seven-month `TrendsSampleData` generator out of `UITestSeed+Trends.swift` into `HealthTracker/Backup/DemoData.swift` as an app-wide `DemoData` enum that both the `-seed-trends` UI-test seed and the developer option call.

## Skills Required
SwiftData.

## Acceptance Criteria
- [ ] `HealthTracker/Backup/DemoData.swift` holds `DemoData.seed(into:)` plus its private food list and SplitMix64 generator; the seed (2026), order of random draws and output are unchanged.
- [ ] `seed(into:)` isn't main-actor bound, so it can run in a background context, and writes per-day records only through `CalorieGoal.set` and `DailyActivityStore.upsert`.
- [ ] `UITestSeed.seedTrendsIfRequested` keeps its `-ui-testing` guard and calls `DemoData.seed`.
- [ ] `TrendsTests` pass on CI (Verification: CI's macOS and iOS jobs).

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
`HealthTracker/App/UITestSeed+Trends.swift`, new `HealthTracker/Backup/DemoData.swift`.

## Input Dependencies
None.

## Output Artifacts
`DemoData.seed(into:)`.

## Implementation Notes
<details>
Cut the enum and helpers verbatim; rename `TrendsSampleData` to `DemoData` and `SampleFood` to `DemoFood`. Drop `@MainActor` from `seed`. Keep the closing `context.save()`.
</details>
