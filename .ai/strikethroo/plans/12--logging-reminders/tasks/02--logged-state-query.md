---
id: 2
group: "store"
dependencies: [1]
status: "pending"
created: 2026-12-04
skills:
  - swiftdata
complexity_score: 3
---
# Logged state query in HealthStore

## Objective
A HealthStore query that tells the reminder planner, for a range of days, which meal types have at least one entry and which days have a weight, with no schema change.

## Skills Required
SwiftData fetches.

## Acceptance Criteria
- [ ] A HealthStore function loads the HealthCore logged-state value for `days` days from a first `LoggedDay`, in a `ModelContext`.
- [ ] Meals use each meal's own `loggedDay`; a meal counts only if it has at least one entry. Weights of any origin count, by their local day in the passed time zone.
- [ ] A HealthStore test: a lunch with an entry counts, an empty dinner doesn't, a Health-origin weight counts, days outside the range are ignored.
- [ ] No `Schema*.swift`, `MigrationPlan.swift` or `Backup*.swift` file changes.

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
New file `Packages/HealthStore/Sources/HealthStore/ReminderState.swift`. HealthStore never imports SwiftUI, UIKit or AppKit.

## Input Dependencies
Task 1's logged-state type.

## Output Artifacts
The query the iOS `ReminderScheduler` calls.

## Implementation Notes
<details>
Test philosophy: write a few tests, mostly integration; one test covering the counted and not-counted cases is enough. HealthStore tests only run on a Mac (CI).
Use `DayWindow.bounds(from:through:)` and `WeightEntry.between(_:and:)` from `Queries.swift`. Weight entries have no time zone field; use the passed `timeZone`.
</details>
