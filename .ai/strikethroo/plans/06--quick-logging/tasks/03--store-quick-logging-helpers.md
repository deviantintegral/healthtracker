---
id: 3
group: "store"
dependencies: [1, 2]
status: "completed"
created: 2026-12-03
skills:
  - swiftdata
  - unit-testing
complexity_score: 6
complexity_notes: "Queries, relog and two copy helpers share the same snapshot rule and test fixtures, so they stay together."
---
# HealthStore queries, relog, Log Again and paste helpers

## Objective
Give the app tested helpers for recents, favourites, the last amount, re-logging an entry, Log Again and Paste, all mapping to HealthCore's rules.

## Skills Required
SwiftData; Swift Testing.

## Acceptance Criteria
- [x] `FoodEntry.recentHistory` fetches the latest 200 entries by `createdAt`; `Food.recents(from:limit:)` ranks them with HealthCore into foods with their last amount; `Food.favorites` fetches favourites by name; `Food.lastLoggedAmount` gives the food's last amount.
- [x] `FoodEntry.relog(_:)` returns a new, unattached entry using the snapshot rule, keeping the Food link when the food exists, with a fresh `syncID`, `healthSyncVersion` 1 and new `createdAt`.
- [x] `FoodEntry.logAgain(_:now:timeZone:in:)` and `Meal.logAgain(now:timeZone:in:)` resolve today's target meal(s) with HealthCore, create a meal only when needed, insert the re-logged entries and return the target meals.
- [x] `Meal.paste(onto:timeZone:in:)` creates a new meal on the day at the source's time of day, with the source's type and note, and re-logs every entry.
- [x] `Meal.withID(_:in:)` resolves a copied meal's identifier in any context, or `nil` once deleted.
- [x] HealthStore tests cover recents order/limit/deleted foods, favourites, relog (current label, deleted food, no longer scales), Log Again into an existing and a new meal and onto today, paste onto another day and today, resolving from a second context, and undo of each in one step. They pass on macOS CI.

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
SwiftData; no SwiftUI imports in HealthStore.

## Input Dependencies
Task 1 (rules), task 2 (SchemaV5).

## Output Artifacts
`Packages/HealthStore/Sources/HealthStore/QuickLogging.swift` for tasks 4–7.

## Implementation Notes
<details>

- Re-logged entries in one action get strictly increasing `createdAt` values so `sortedEntries` keeps the source order.
- A new target meal is timestamped `now` in the current time zone with the source's type (overriding the time-of-day default).
- Several source meals of one type in a multi-meal Log Again share one new meal.
- Undo test: attach an `UndoManager` with `groupsByEvent = false`, wrap the call in one group, undo, and check counts.
- Test philosophy: write a few tests, mostly integration. Critical workflows only; don't test SwiftData itself.
</details>
