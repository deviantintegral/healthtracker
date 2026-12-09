---
id: 5
group: "healthstore"
dependencies: [2, 3]
status: "completed"
created: 2026-12-09
skills:
  - swiftdata
  - swift
complexity_score: 5
execution_profile: "standard-implementation"
---
# HealthStore: goal loader, Trends goal and watch snapshot fields

## Objective
Add the one HealthStore loader that assembles the planner's inputs and returns its result, and use it to fill `TrendReport`'s goal (through `TrendLoader`) and the `WatchSnapshot` goal fields (through `WatchLogging.swift`).

## Skills Required
SwiftData queries; Swift.

## Acceptance Criteria
- [ ] A public loader (e.g. `WeightGoalStatus.load(today:timeZone:in:)`) reads the goal, profile, weigh-ins (trend), the last 28 complete days' food totals (computed, never stored) and Active Energy (`DailyActivityStore.activity(from:through:in:)`), and today's calorie goal. It returns the maintenance estimate (also when no goal is set, for the Daily Goal warning), the goal record and the planner result (nil with no goal).
- [ ] `TrendLoader` passes the goal kg into `TrendReport`.
- [ ] The watch snapshot builder fills `goalKilograms`, `weightToGoKilograms`, `goalDate` (target or projected) and the reached flag from the same loader.
- [ ] HealthStore tests (macOS job) seed weigh-ins, meals, activity, profile and goal, and check the loader's result and the snapshot fields; no goal → nil fields.
- [ ] Mac: `scripts/mac-vm/run.sh packages` passes (or exit 75 noted).

## Technical Requirements
`Packages/HealthStore/Sources/HealthStore/` (new file, `TrendLoader.swift`, `WatchLogging.swift`, `DaySummary.swift` / `Queries.swift` for daily totals). Daily totals use existing HealthCore nutrition maths.

## Input Dependencies
Tasks 2 (planner, carriers) and 3 (models, helpers).

## Output Artifacts
The loader every screen calls (tasks 7–10).

## Implementation Notes
<details>
Test philosophy: write a few tests, mostly integration. Test custom business logic, critical workflows, edge cases and integration points; not framework behaviour, trivial getters/setters or obvious code. Combine related scenarios into one test where it reads well.

- Find how Today computes eaten kcal for a day and reuse it over the window; prefer one range fetch over 28 queries.
- Keep the loader synchronous on the passed context like `TrendLoader`.
</details>
