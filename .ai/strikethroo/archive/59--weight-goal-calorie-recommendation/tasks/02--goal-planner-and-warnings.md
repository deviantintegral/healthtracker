---
id: 2
group: "healthcore-goals"
dependencies: [1]
status: "completed"
created: 2026-12-09
skills:
  - swift
  - unit-testing
complexity_score: 5
execution_profile: "standard-implementation"
---
# HealthCore: WeightGoalPlanner, CalorieGoalWarning and display carriers

## Objective
Add `WeightGoalPlanner` (recommendation / projection / reached / unavailable), `CalorieGoalWarning` rules, the optional goal on `TrendReport`'s weight section, and the optional goal fields on `WatchSnapshot`, all tested on Linux.

## Skills Required
Swift (Foundation only) and swift-testing on Linux.

## Acceptance Criteria
- [ ] `WeightGoalPlanner` takes the goal record, current trend weight, maintenance estimate (or its unavailable reason), today's calorie goal (optional) and today, and returns exactly one of: **recommendation** (target date in the future: daily change = (goal − trend) × 7,700 ÷ days left; recommended = maintenance + change rounded to nearest 10 kcal, with warnings); **projection** (no date or date passed; needs a calorie goal else unavailable "set a daily goal"; change = calorie goal − maintenance; zero or wrong sign → "not moving towards the goal" with no date; else date = today + (goal − trend) × 7,700 ÷ change, beyond 2 years flagged as "more than 2 years"; carries warnings on today's goal); **reached** (within 0.5 kg, or passed in the direction given by goal vs start weight; carries maintenance as the suggestion); **unavailable** (no trend or no maintenance, with the reason). It also reports whether the target date passed and the weight to go.
- [ ] `CalorieGoalWarning` returns zero or more of: below floor (1,200; 1,500 when sex is male); fast pace when |(goal − maintenance) × 7 ÷ 7,700| > 1% of trend weight per week (needs maintenance; floor doesn't).
- [ ] `TrendReport` (weight section) carries an optional goal kg; `TrendReport.make` accepts it with a default of nil so existing callers compile.
- [ ] `WatchSnapshot` gains optional `goalKilograms`, `weightToGoKilograms`, `goalDate` and a reached flag; a JSON snapshot without them decodes with nil, and a new one round-trips.
- [ ] Tests cover: recommendation for losing and gaining; rounding; floor and pace warnings (female/notSet 1,200, male 1,500); projection normal, zero, wrong sign, >2 years, passed target date → projection; no calorie goal → unavailable; reached within 0.5 kg; passing the goal while losing is reached, not a gain goal; snapshot old/new decoding.
- [ ] `cd Packages/HealthCore && swift test` passes with no warnings.

## Technical Requirements
`Packages/HealthCore/Sources/HealthCore/Goals/`, `Trends/TrendReport.swift`, `Watch/WatchSnapshot.swift`, tests in `Packages/HealthCore/Tests/HealthCoreTests/`. Use the constants from task 1.

## Input Dependencies
Task 1's types, constants and `MaintenanceEstimator` result type.

## Output Artifacts
Planner result type and warnings API used by HealthStore's loader (task 5) and every screen (tasks 7–10); `TrendReport` and `WatchSnapshot` fields filled by task 5.

## Implementation Notes
<details>
Test philosophy: write a few tests, mostly integration. Test custom business logic, critical workflows, edge cases and integration points; not framework behaviour, trivial getters/setters or obvious code. Combine related scenarios into one test where it reads well.

- Model the result as an enum with associated values so screens switch over it. Include the maintenance value and source in every case that has one, so Settings can footnote it.
- Days left = days from today to the target day (target > today). Match how `WatchSnapshot` encodes dates elsewhere.
- Warnings are an enum array, not strings; UI owns wording.
- Check every `TrendReport.make` / `WatchSnapshot(` call site (`grep -rn` over `HealthTracker/`, `HealthTrackerWatch/`, `Packages/`) and keep them compiling via defaults. List app call sites touched so the orchestrator builds on a Mac VM.
- Follow PRE_TASK_EXECUTION's RED → GREEN.
</details>
