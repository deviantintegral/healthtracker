---
id: 2
group: "store"
dependencies: [1]
status: "completed"
created: 2026-12-16
skills:
  - swiftdata
  - swift-testing
complexity_score: 4
execution_profile: "standard-implementation"
---
# HealthStore: named barcode foods and clearing matching checks

## Objective
Let `BarcodeFoodStore` create a food with an edited name and brand (re-cased by default), and add `PendingScan.clearIfLabelMatches(in:)` (plan 74, "HealthStore").

## Skills Required
SwiftData through HealthStore's helpers; Swift Testing.

## Acceptance Criteria
- [ ] `BarcodeFoodStore.food(for:region:in:catalogues:)` gains optional `name` and `brand` parameters. A created food takes the trimmed name (the `ProductNameCasing.display` of the product name when nil or blank) and trimmed brand (nil when blank; the re-cased product brand when nil). Values, servings and barcode unchanged. An `.existing` food is returned untouched.
- [ ] `makeFood(from:)` re-cases by default; `UITestSeed` and other callers compile unchanged.
- [ ] `PendingScan.clearIfLabelMatches(in:) -> Bool` deletes a ready correction whose `correction?.clearsByItself == true` and returns true; returns false and changes nothing for a differing, incomparable, not-ready, food-missing correction or a new food's draft. Doesn't save.
- [ ] HealthStore tests cover the overrides, default re-casing, the existing food, and each clearing case; `swift test --package-path Packages/HealthStore` passes on a Mac VM (`scripts/mac-vm/run.sh packages`; exit 75 means no VM, leave it to CI).

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
HealthStore never imports SwiftUI, UIKit or AppKit. No schema change.

## Input Dependencies
Task 1 (`ProductNameCasing`, `clearsByItself`).

## Output Artifacts
The new `BarcodeFoodStore.food` signature (task 3, 4) and `clearIfLabelMatches` (task 7).

## Implementation Notes
<details>
- `Packages/HealthStore/Sources/HealthStore/BarcodeFoodStore.swift`, `PendingScans.swift`. Follow their doc-comment style; update the doc comment of `food(for:)` ("A new food has the product's name…") to say the name is re-cased or the given one.
- Existing tests: `ls Packages/HealthStore/Tests/HealthStoreTests | grep -i -e barcode -e pending`. Update any assertion on an all-caps product name.
- Build the correction cases like the existing PendingScan tests do (`queue`, `begin`, `finish(with: .draft(...))`).

Test philosophy: write a few tests, mostly integration. Test custom business logic, critical workflows, edge cases and error conditions in core functionality; do not test framework behaviour, trivial getters/setters or static configuration. Combine related scenarios into one test where it reads well.
</details>
