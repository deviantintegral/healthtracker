---
id: 2
group: "healthstore"
dependencies: [1]
status: "completed"
created: 2026-12-06
skills:
  - swiftdata
  - swift-testing
complexity_score: 5
execution_profile: "standard-implementation"
---
# Today's meals and food search in WatchSnapshotStore

## Objective
`WatchSnapshotStore.snapshot` adds today's meals built from `Meal.on(day, in:)`; `WatchSnapshotStore.search` answers a watch search from the user's own foods and recipes.

## Skills Required
swiftdata, swift-testing

## Acceptance Criteria
- [x] Meals come from `Meal` records (two meals of the same type and time stay separate), energy summed from entries' nutrients, entries in logged order.
- [x] `search` matches with `Food.matches`, ranks recently logged foods first, gives each `Food.suggestedAmount`, leaves out foods with none, caps at `WatchSnapshot.maximumFoods`, and includes recipes.
- [x] HealthStore tests cover these in `WatchLoggingTests` and pass on the Mac VM (`scripts/mac-vm/run.sh packages`).

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
SwiftData queries in HealthStore's `WatchLogging.swift`; no UI frameworks.

## Input Dependencies
Task 1's `WatchSnapshot.Meal` and builder.

## Output Artifacts
`WatchSnapshotStore.search` for `WatchLink`.

## Implementation Notes
<details>
The bundled reference catalogue is never searched; only `Food` records. Tests: write a few tests, mostly integration; cover the ranking, recipe match and missing-amount rules.
</details>
