---
id: 2
group: "healthstore"
dependencies: [1]
status: "completed"
created: 2026-12-16
skills:
  - swiftdata
  - swift-testing
complexity_score: 4
execution_profile: "demanding"
---
# HealthStore helper: move logged foods to a day and meal type

## Objective
Add one HealthStore helper, built on `FoodEntry.move`, that moves entries to a target day and meal type using task 1's destination rule, so the editor's Meal and Date fields and the Mac's ⌃⌘1–4 shortcuts share one write path.

## Skills Required
SwiftData in `Packages/HealthStore` and Swift Testing (macOS job).

## Acceptance Criteria
- [ ] A public helper (for example `FoodEntry.move(_:toDay:mealType:now:timeZone:in:)`) applies the HealthCore destination rule: no change, `Meal.moveIn` into the latest saved meal of that type, or `Meal.paste(_:moving: true, intoNewMealAt:…)` so the new meal is stored with the entries. Returns the destination meal.
- [ ] Never inserts an empty meal; never sets `entry.meal` itself.
- [ ] Tests against an in-memory store cover: same day new type; other day same type (time of day kept); two meals of the type (joins the latest); emptied source meal deleted; `createdAt` kept; `healthSyncVersion` bumped; same type and day changes nothing.
- [ ] `scripts/mac-vm/run.sh packages` passes (or exit 75: leave to CI).

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
Callers wrap it in `ModelContext.edit(undoManager:_:)`; the helper doesn't save. HealthStore never imports SwiftUI.

## Input Dependencies
Task 1's destination rule.

## Output Artifacts
The helper, used by tasks 4 and 5.

## Implementation Notes
<details>
Put it in `Packages/HealthStore/Sources/HealthStore/QuickLogging.swift` next to `moveIn` and `Meal.paste`. Fetch the day's meals with `Meal.on(day, in:)`. Tests go beside the existing quick-logging tests in `Packages/HealthStore/Tests/HealthStoreTests`.

Test philosophy: write a few tests, mostly integration. Test custom business logic, critical workflows, edge cases of core functionality and integration points. Don't test framework behaviour, trivial getters or obvious code. Combine related scenarios into a few tests.
</details>
